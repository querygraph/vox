#let night = rgb("#03293c")
#let ink = rgb("#142e3a")
#let blue = rgb("#085978")
#let gold = rgb("#efae35")
#let copper = rgb("#9d490e")
#let paper = rgb("#eff5f8")
#let sans = "Avenir Next"
#let mono = ("Menlo", "STIX Two Math")
#let rule() = line(length:100%, stroke:.65pt+rgb("#b3c8d0"))
#let label(words) = text(font:sans, weight:"bold", size:8.8pt, tracking:1.1pt, words)
#let sun(size) = box(width:size, height:size, baseline:11%)[#circle(radius:size/2, fill:gold)]
#set document(title:"The Vox Guide", author:"Alexy Khrabrov",
  description:"Verified OxCaml with AnTT")
#set page(paper:"us-letter", margin:(x:64pt, top:65pt, bottom:62pt),
  header:[
    #set text(fill:night)
    #sun(9pt) #h(3pt) #label("VOX") #h(1fr) #label("VERIFIED OXCAML")
    #v(-4pt)
    #rule()
  ],
  footer:[
    #rule()
    #v(-4pt)
    #set text(font:sans, size:9pt, fill:night)
    #link("https://github.com/querygraph/vox")[github.com/querygraph/vox]
    #h(1fr)
    #context counter(page).display("1")
  ])
#set text(font:("STIX Two Text","STIX Two Math"), size:12pt, fill:ink, lang:"en")
#set par(leading:.57em, spacing:1em)
#set enum(spacing:7pt, indent:3pt)
#set list(spacing:7pt, indent:2pt)
#show link: set text(fill:blue)
#show heading: set text(font:sans, fill:night, weight:"bold")
#show heading.where(level:1): set text(size:22pt)
#show heading.where(level:2): set text(size:15pt, fill:blue)
#show heading.where(level:3): set text(size:13pt, fill:copper)
#show raw: set text(font:mono, size:9.6pt, fill:blue)
#show raw.where(block:true): it => block(
  width:100%, inset:(x:11pt,y:9pt), fill:paper, stroke:(left:1.8pt+blue),
  breakable:false,
)[
  #set par(leading:.46em)
  #show raw: set text(font:mono, size:9.15pt, fill:night)
  #it
]
#show quote.where(block:true): it => block(
  width:100%,inset:(x:14pt,y:10pt),stroke:(left:2pt+gold),breakable:false,
)[#it.body]
#set figure(gap: 7pt)
#show figure.caption: set text(font:sans, size:10pt, fill:blue)
#show figure.caption: set par(leading:.45em)
#set table(inset:6pt, stroke:none, fill:(x,y)=>if y == 0 {night} else if calc.odd(y) {paper} else {rgb("#f9fbfd")})
#show table: set text(font:sans, size:10.2pt)
#show table.cell.where(y:0): set text(fill:white, weight:"bold")
#show table: it => {
  show raw: set text(size:8.8pt)
  it
}
#show heading.where(level:1): it => {
  if not ([Start here today], [What the public proof says]).contains(it.body) {
    pagebreak(weak:true)
  }
  it
}
#show heading.where(level:2): it => {
  if (
    [Run before installing],
    [Compile an ordinary client],
    [What must happen before we can reuse a worker?],
    [Follow one byte],
    [Choose a Linux host],
    [Follow one operation],
    [Follow A through the proof],
    [Read the trust statement],
    [V4 · Make it a language people choose],
    [The first Aurox client],
    [What an independent reviewer can check],
  ).contains(it.body) { pagebreak(weak:true) }
  it
}
#align(left)[
  #v(55pt)
  #block(width:100%, fill:night, inset:(x:24pt, y:28pt))[
    #set text(font:sans,fill:white)
    #sun(14pt) #h(5pt) #text(fill:gold)[#label("A MODULE OF YOUR OWN")]
    #v(12pt)
    #text(size:39pt,weight:"bold")[$title$]
    #v(2pt)
    #text(size:21pt,weight:"medium")[$subtitle$]
  ]
  #v(16pt)
  #link("https://chiefscientist.org/")[#text(font:sans,size:18pt)[$for(author)$$author$$endfor$]]
  #v(1fr)
  #rule()
  #v(9pt)
  #text(font:sans,weight:"bold",fill:night)[$firstpair-publisher$] \
  // Pandoc escapes the second slash in a URL passed as Typst markup.
  #link("$firstpair-publisher-url$".replace("\\/", "/"))[firstpair.press]
  #v(10pt)
  Version $firstpair-version$ \
  Source commit #text(font:"Menlo",size:9pt)[$firstpair-commit$]
  #v(33pt)
]
#pagebreak()
#{
  set text(size:10.8pt)
  set par(leading:.45em)
  show outline.entry.where(level:1): set text(weight:"bold")
  outline(depth:2,indent:1.2em)
}
$body$
