#let data = json("composition.json")
#let navy = rgb("#002d72")
#let blue = rgb("#0f62fe")
#let gray = rgb("#525252")
#let paper = rgb("#f4f4f4")
#set document(title: data.title)
#set page(width: data.width * 1pt, height: data.height * 1pt, margin: (x: 58pt, y: 54pt), numbering: "1")
#set text(font: "Libertinus Serif", size: 11.5pt, lang: "es")
#set par(leading: 0.7em, spacing: 1.1em, justify: false)

#let marker(number) = super(link(label("nota-" + str(number)), text(fill: blue, str(number))))
#let paragraph(block) = block.segments.enumerate().map(((index, run)) => {
  let value = run.at("text", default: none)
  if value == none {
    marker(run.note)
  } else {
    if index == 0 and block.kind == "heading" {
      value = value.replace(regex("^#{1,3} "), "")
    }
    if index == 0 and block.kind == "quote" {
      value = value.replace(regex("^> "), "")
    }
    value.split("\n").map(line => text(line)).join(linebreak())
  }
}).join()

#let section(title) = [
  #text(fill: navy, weight: "bold", size: 22pt, title)
  #v(8pt)
  #line(length: 100%, stroke: blue)
]

#let cover = [
  #grid(columns: (2fr, 1fr, 1fr), gutter: 5pt,
    rect(width: 100%, height: 24pt, fill: navy, stroke: none),
    rect(width: 100%, height: 24pt, fill: blue, stroke: none),
    rect(width: 100%, height: 24pt, fill: rgb("#33b1ff"), stroke: none))
  #v(48pt)
  #text(fill: navy, weight: "bold", size: 36pt, data.title)
  #parbreak()
  #text(fill: gray, size: 14pt, "Borrador de trabajo")
]

#for (index, page) in data.pages.enumerate() {
  if index > 0 and (page.kind == "sources" or data.pages.at(index - 1).kind == "cover") {
    pagebreak(weak: true)
  }
  if page.kind == "cover" {
    cover
  } else if page.kind == "narrative" {
    for item in page.blocks {
      let content = paragraph(item)
      if item.kind == "heading" {
        block(above: 12pt, below: 6pt, sticky: true, text(weight: "bold", size: 17pt, fill: navy, content))
      } else if item.kind == "quote" {
        block(width: 100%, fill: paper, inset: 12pt, breakable: false, content)
      } else {
        content
        parbreak()
      }
    }
    let quote = page.at("quote", default: none)
    if quote != none {
      block(width: 100%, fill: paper, inset: 16pt, breakable: false)[
        #text(size: 20pt, fill: navy, quote.before)#text(size: 20pt, fill: blue, quote.at("accent", default: ""))#text(size: 20pt, fill: navy, quote.after)
      ]
    }
    if page.figures.len() > 0 {
      grid(columns: (1fr,) * page.figures.len(), gutter: 12pt, ..page.figures.map(figure => block(
        width: 100%, inset: 10pt, fill: paper, breakable: false,
        [#text(fill: blue, size: 24pt, weight: "bold", figure.value)
         #parbreak()
         #text(fill: gray, size: 10pt, figure.title + ", p. " + str(figure.page))
         #if "note" in figure { marker(figure.note) }],
      )))
    }
  } else if page.kind == "timeline" {
    section("Cronología")
    table(columns: (1fr, 3fr, 2fr), inset: 7pt, stroke: (x: none, y: 0.4pt + gray),
      table.header([*Fecha*], [*Hecho*], [*Fuente*]),
      ..data.chronology.map(event => (text(event.date), text(event.fact), text(event.title))).flatten(),
    )
  } else if page.kind == "sources" {
    section("Fuentes")
    for note in data.notes {
      [#block(above: 9pt, below: 4pt, sticky: true,
        text(fill: navy, weight: "bold", str(note.number) + ". " + note.title + ", p. " + str(note.page)))
        #label("nota-" + str(note.number))]
      text(note.excerpt)
      parbreak()
    }
  }
}
