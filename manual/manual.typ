// The Carciofo manual. The general chapters are written here, the firmware
// chapters come from the README of every firmware in src/, collected into
// build/data.json by build.py.

#import "@preview/cmarker:0.1.10"

#let data = json("build/data.json")

#let cobalt = rgb("#1d4e9e")
#let cobalt-deep = rgb("#143b7c")
#let teal = rgb("#2e9e93")
#let terracotta = rgb("#c9663f")
#let verde = rgb("#5e8c4a")
#let limone = rgb("#f3c74f")
#let cream = rgb("#faf3e3")
#let cream-soft = rgb("#fffbf1")
#let ink = rgb("#22304a")
#let ink-soft = rgb("#51607d")
#let stripe = rgb("#b8382f")
#let accents = (cobalt, teal, terracotta, verde)

#let accent = state("accent", cobalt)
#let serif = "Fraunces"
#let sans = "Work Sans"

#let maiolica(size: 21mm) = tiling(size: (size, size), relative: "self",
  image("assets/pattern.svg", width: size, height: size))

// The band from the flasher's hero: a cobalt line with triangles in the four
// glazes above and below it. Drawn here rather than tiled, so it has no
// seams. A triangle sits on every grout joint of 14 mm and 21 mm tiles.
#let band-unit = 3.5mm
#let band-tip = band-unit * 9 / 22
#let band-line = band-unit * 8 / 22
#let band-height = 2 * band-tip + band-line
#let band(width: 148mm) = box(width: width, height: band-height, clip: true, {
  let glazes = (terracotta, limone, verde, teal)
  let lap = 0.2mm
  let (u, t, l) = (band-unit, band-tip, band-line)
  for i in range(int(calc.ceil(width / u)) + 1) {
    let x = i * u - u / 2
    let fill = glazes.at(calc.rem(i, glazes.len()))
    place(top + left, polygon(fill: fill,
      (x, t + lap), (x + u, t + lap), (x + u / 2, 0pt)))
    place(top + left, polygon(fill: fill,
      (x, t + l - lap), (x + u, t + l - lap), (x + u / 2, band-height)))
  }
  place(top + left, dy: t, rect(width: 100%, height: l, fill: cobalt))
})

// Tiles from the top of the page down to `bottom`, ending on a whole row.
// The band's line covers that edge, so only its tips reach into the tiles.
#let tiled-head(bottom, size: 21mm, width: 148mm) = {
  let rows = calc.ceil(bottom / size)
  place(top + left, dy: bottom - rows * size,
    rect(width: width, height: rows * size, fill: maiolica(size: size)))
  place(top + left, dy: bottom - band-tip, band(width: width))
}

#let eyebrow = state("eyebrow", none)

#let diamond(fill: limone, size: 4pt) = box(rotate(45deg,
  rect(width: size, height: size, fill: fill)))

#let month(date) = {
  let (y, m, d) = date.split("-").map(int)
  datetime(year: y, month: m, day: d).display(
    "[day padding:none] [month repr:long] [year]")
}

#let markdown(text, base: none) = cmarker.render(text, scope: (
  image: (path, alt: none) => image(
    if base == none { path } else { "/" + base + "/" + path }, alt: alt),
))

// ---------------------------------------------------------------- styles

#set document(title: "Carciofo manual", author: "wgd modular")
#set text(font: sans, size: 9pt, fill: ink, lang: "en")
#set par(justify: false, leading: 0.68em, spacing: 1.05em)
#set page(
  paper: "a5",
  margin: (x: 15mm, top: 19mm, bottom: 18mm),
  fill: cream-soft,
  header: context {
    let page-no = here().page()
    let openers = query(heading.where(level: 1))
    if openers.any(h => h.location().page() == page-no) { return }
    let before = query(heading.where(level: 1).before(here()))
    set text(size: 7pt, fill: ink-soft)
    grid(columns: (1fr, auto), align: (left, right),
      text(font: serif, style: "italic",
        if before.len() > 0 { before.last().body }),
      text(font: serif, style: "italic", fill: cobalt)[Carciofo])
    v(-1.6mm)
    line(length: 100%, stroke: 0.4pt + limone)
  },
  footer: context align(center, box(width: 7mm, height: 7mm,
    align(center + horizon, {
      place(center + horizon, rotate(45deg,
        rect(width: 4.6mm, height: 4.6mm, fill: limone, radius: 0.4mm)))
      text(size: 7pt, weight: 600, fill: cobalt-deep,
        counter(page).display())
    }))),
)

#show link: set text(fill: cobalt)
#set strong(delta: 200)
#show raw: set text(font: "DejaVu Sans Mono", size: 0.9em)
#show raw.where(block: true): it => block(width: 100%, fill: cream,
  radius: 2mm, inset: (x: 3.5mm, y: 3mm), it)

#set list(body-indent: 0.6em, spacing: 0.8em)
#set enum(spacing: 0.8em)

#set table(stroke: none, inset: (x: 5pt, y: 4.2pt))
#show table.cell.where(y: 0): set text(fill: white, weight: 600)
#show table: it => {
  // Markdown tables come with auto columns, let the last one take the rest.
  if it.columns.len() > 1 and it.columns.last() == auto {
    table(columns: it.columns.slice(0, -1) + (1fr,), align: it.align,
      ..it.children)
  } else {
    context block(radius: 2mm, clip: true,
      stroke: 0.6pt + accent.get().lighten(55%),
      { set text(size: 8pt); it })
  }
}

// Colours a chapter: headings, tables and list markers take its accent.
#let themed(colour, body) = {
  accent.update(colour)
  set table(fill: (_, y) => if y == 0 { colour } else if calc.even(y) { cream })
  set list(marker: diamond(fill: colour, size: 3.2pt))
  body
}

#show heading: set text(font: serif)
#show heading.where(level: 1): it => {
  pagebreak(weak: true)
  context {
    let colour = accent.get()
    let head = 28mm
    place(top + left, dx: -15mm, dy: -19mm,
      box(width: 148mm, height: head, tiled-head(head, size: 14mm)))
    v(head + band-height - band-tip - 19mm + 6mm)
    let kicker = eyebrow.get()
    if kicker != none {
      block(below: 2.2mm, text(size: 7pt, weight: 600, tracking: 0.14em,
        fill: colour, upper(kicker)))
    }
    block(below: 6mm, {
      text(size: 24pt, weight: 600, fill: colour.darken(15%), it.body)
    })
  }
}
#show heading.where(level: 2): it => context block(above: 1.6em, below: 0.8em,
  sticky: true, {
    diamond(fill: limone, size: 4.2pt)
    h(2.2mm)
    text(size: 12.5pt, weight: 600, fill: accent.get().darken(10%), it.body)
  })
#show heading.where(level: 3): it => block(above: 1.3em, below: 0.6em,
  sticky: true, text(size: 10pt, weight: 600, fill: ink, it.body))

// A boxed panel in the style of the flasher's plaques.
// It stays on one page unless it is too tall for that.
#let plaque(colour: cobalt, inset: 4mm, body) = context {
  let inner = block(width: 100%, radius: 2.2mm, stroke: 0.5pt + limone,
    inset: inset, body)
  let height = measure(inner, width: 118mm - 2.4mm).height
  block(width: 100%, fill: cream-soft, radius: 3mm, stroke: 1.1pt + colour,
    inset: 1.2mm, breakable: height > 140mm, inner)
}

// Labels for the drawings. Positions are in millimetres from the left edge
// of the page and the top of the figure, as in the SVG files.
#let figure-at(x, y, body) = place(top + left, dx: x * 1mm - 15mm,
  dy: y * 1mm, body)
#let tag(body) = text(weight: 600, size: 6pt, tracking: 0.18em,
  fill: ink-soft, upper(body))
#let pin(body, fill: ink) = text(weight: 600, size: 7pt, fill: fill, body)
#let callout(title, body, fill: cobalt-deep) = {
  text(font: serif, weight: 600, size: 9.5pt, fill: fill, title)
  linebreak()
  text(size: 7.8pt, body)
}
#let dot(x, y, fill) = figure-at(x - 0.6, y - 0.6, circle(radius: 0.6mm,
  fill: fill))
#let wire(x0, y0, x1, stroke) = figure-at(calc.min(x0, x1), y0,
  line(length: calc.abs(x1 - x0) * 1mm, stroke: 0.5pt + stroke))

// ----------------------------------------------------------------- cover

#let tiles-end = 189mm
// One artichoke of the 21 mm tiles. Everything laid over the tiles starts and
// ends on this grid, so no edge cuts through an artichoke.
#let cell = 10.5mm
#let foot(body) = place(top + left, dy: tiles-end + band-line,
  block(width: 100%, height: 210mm - tiles-end - band-line,
    align(center + horizon, body)))

#page(margin: 0pt, header: none, footer: none, fill: cream-soft)[
  #tiled-head(tiles-end)
  #foot(text(font: serif, size: 10pt, style: "italic", fill: cobalt-deep,
    tracking: 0.04em)[wgd modular])
  #place(top + left, dx: 9 * cell, dy: cell, block(width: 4 * cell,
    height: 16 * cell, align(center + horizon,
      block(stroke: 2pt + cream-soft, radius: 1.5mm, clip: true,
        image("assets/panel.png", height: 16 * cell - 4mm)))))
  #place(top + left, dx: cell, dy: 3 * cell, block(width: 7 * cell, {
    block(height: 10 * cell, fill: cream-soft, radius: 6mm,
      stroke: 2pt + cobalt, inset: 1.6mm,
      block(width: 100%, height: 100%, radius: 4.6mm, stroke: 1pt + limone,
        inset: (x: 5mm), align(center + horizon, {
          image("assets/mark.svg", width: 15mm)
          v(1mm)
          text(font: serif, size: 31pt, weight: 650,
            fill: cobalt-deep)[Carciofo]
          v(-4mm)
          text(font: serif, size: 13pt, style: "italic", fill: ink-soft)[
            User manual]
          v(4mm)
          line(length: 30%, stroke: 0.6pt + limone)
          v(3mm)
          set text(size: 8pt, fill: ink-soft)
          [The 6 HP Daisy module by wgd modular and every firmware it
            runs.]
          v(4.5mm)
          box(fill: cream, radius: 2mm, inset: (x: 3.2mm, y: 2mm),
            stroke: 0.5pt + cobalt.lighten(60%),
            text(size: 7.5pt, weight: 600, fill: cobalt)[
              #if data.release [Release #data.version · ] else [
                Development build · ]
              #month(data.date)])
        })))
  }))
]

#counter(page).update(1)

// -------------------------------------------------------------- contents

#let firmware-ids = data.firmwares.map(fw => fw.id)

#page(header: none)[
  #v(4mm)
  #text(font: serif, size: 20pt, weight: 600, fill: cobalt-deep)[Contents]
  #v(4mm)
  #show outline.entry.where(level: 1): it => {
    let el = it.element
    if el.has("label") and str(el.label) in firmware-ids {
      pad(left: 5mm, top: -0.2mm, text(fill: ink-soft, it))
    } else {
      v(1.6mm)
      text(weight: 600, it)
    }
  }
  #outline(title: none, depth: 1, indent: 0pt)
  #v(1fr)
  #plaque(colour: verde, inset: 3.5mm)[
    #set text(size: 7.5pt, fill: ink-soft)
    This manual is put together from the firmware descriptions in the
    #box(link("https://github.com/" + data.repo)[carciofo-firmware])
    repository,
    so it always matches the firmwares it ships with. It was built from
    commit #raw(data.commit) of #month(data.date).
  ]
]

// ------------------------------------------------------------ the module

#themed(cobalt)[
= The module

#grid(columns: (31mm, 1fr), column-gutter: 6mm,
  image("assets/panel.png", height: 133mm),
  {
    set text(size: 8.5pt)
    set par(spacing: 0.85em)
    [Carciofo is a 6 HP Eurorack module around the Electro-Smith Daisy
      Seed, a small Arm Cortex-M7 board made for audio. It follows the
      Löwenzahnhonig, wgd modular's earlier Daisy module. What it does is
      defined entirely by the firmware it runs, and you can flash a
      different one at any time.]
    v(1mm)
    let item(name, body) = block(below: 2.6mm, {
      text(font: serif, weight: 600, size: 9.5pt, fill: cobalt-deep, name)
      linebreak()
      body
    })
    item[P1 to P4][Four knobs, their job depends on the firmware.]
    item[CV1, CV2][Control voltage inputs for modulation, gates, clocks
      or triggers, 0 V to +5 V. Negative voltages read as 0 V, and so does
      an unpatched input.]
    item[B1, B2][Two buttons, to switch modes, tap a tempo, freeze or
      reach a second layer of the knobs. A short and a long press often do
      different things.]
    item[LED][An RGB LED behind the front panel shows what the firmware
      is doing: its mode, a tempo, a trigger or a frozen buffer.]
    item[IN L, IN R][Stereo audio inputs.]
    item[OUT L, OUT R][Stereo audio outputs.]
  })

== Controls in general

All knobs and CV inputs are read as values between 0 and 1. Where a
firmware sums a CV input with a knob, the knob sets the starting point and
the CV moves it from there. Some firmwares give the knobs a second layer
while a button is held. They use soft pickup: after switching layers a knob
only takes over once it is turned through the value it last had, so
nothing jumps.

Each firmware chapter describes its controls, most of them in a table, and
what the LED shows while you play.

== Saved settings

The firmwares remember what you set with the buttons and on the layers you
reach by holding a button, and bring it back after a power cycle. They save
on their own, two seconds after your last change, so there is nothing to
press. Knobs on the main layer are simply read where they stand. Every
firmware keeps its own settings, so flashing another one and coming back
later loses nothing.

To go back to a firmware's defaults, hold both buttons while powering up. The
LED lights white until you let go. Each firmware chapter lists what it keeps.

== Specifications

#table(columns: (auto, 1fr),
  table.header([Feature], [Details]),
  [Format], [Eurorack, 6 HP],
  [Platform], [Electro-Smith Daisy Seed (1 MB or 65 MB), Arm Cortex-M7],
  [Audio], [Stereo in and out, 48 kHz],
  [Controls], [Four knobs, two buttons, one RGB LED],
  [CV inputs], [Two, 0 V to +5 V],
  [Firmware], [Changed over USB from the browser, see
    #link(<flashing>)[Flashing a firmware]],
)

#pagebreak(weak: true)

== Connecting power <power>

The Carciofo is powered from the bus board of your case through a
#box[10-pin] ribbon cable, whose red edge carries −12 V. Hold the module with
its back towards you and the top up: the red stripe goes on the right of the
power header. At the other end it goes to the side of the bus board marked
−12 V.

// The back of the board drawn 1:1 from the KiCad files, with a magnified
// detail of the header.

// Columns of the header in the detail, left to right.
#let columns = (88.33, 95.41, 102.5, 109.58, 116.67)
#block(height: 119.5mm, width: 100%, below: 3mm, {
  figure-at(0, 0, image("assets/power.svg", width: 148mm))
  figure-at(15, 6, block(width: 27mm, stack(spacing: 2.6mm,
    par(leading: 0.4em, text(font: serif, style: "italic", weight: 600,
      size: 12pt, fill: cobalt-deep)[Seen from the back]),
    line(length: 10mm, stroke: 0.8pt + limone),
    text(size: 7.5pt, fill: ink-soft)[With the top up, as it sits in the
      case.],
  )))
  figure-at(44, 1.2, box(width: 10mm, tag[Top]))
  figure-at(44, 116.8, box(width: 29.25mm, align(center, tag[Bottom])))
  figure-at(72, 0.6, text(size: 7.5pt, style: "italic", fill: ink-soft)[
    ↑ To the bus board])

  dot(69.38, 12.75, stripe)
  wire(69.38, 12.75, 79.5, stripe)
  figure-at(80.5, 8.15, block(width: 52mm, callout(fill: stripe)[Red
    stripe][−12 V. It goes on the right, toward the edge of the board.]))

  dot(56, 65, cobalt-deep)
  wire(42.5, 65, 56, cobalt-deep)
  figure-at(15, 61.4, block(width: 27mm, callout[Daisy Seed][Its USB
    connector at the top is for #link(<flashing>)[flashing].]))

  for (x, body, fill) in ((columns.at(0), [+12 V], ink),
      (columns.at(4), [−12 V], stripe)) {
    figure-at(x - 6, 66.4, box(width: 12mm, align(center,
      pin(fill: fill, body))))
  }
  figure-at(columns.at(1), 65.4, line(length: (columns.at(3)
    - columns.at(1)) * 1mm, stroke: 0.5pt + ink-soft))
  figure-at(columns.at(2) - 6, 66.4, box(width: 12mm, align(center,
    pin[GND])))
  figure-at(80.5, 74, block(width: 52mm, callout[Under the plug][The board
    is marked too, with +12 and −12 beside the pins and _red stripe_ along
    the edge. The print is small, and the plug covers it.]))
})

#plaque(colour: terracotta, inset: 3mm)[
  #set text(size: 8pt)
  Switch off your case before you plug in or unplug a module, and make sure
  the plug sits on all ten pins. If the cable goes on the wrong way round,
  diodes on the Carciofo keep the power out and the module simply stays
  off. Turn the plug around and it will start.
]
]

// -------------------------------------------------------------- building

#themed(terracotta)[
= Building the module

// A numbered step. The circle carries the number, the title is a heading.
#let step(number, title) = {
  show heading: it => it.body
  block(above: 0mm, below: 3.4mm, sticky: true, grid(
    columns: (8mm, 1fr), column-gutter: 2.6mm, align: horizon,
    circle(radius: 4mm, fill: terracotta, align(center + horizon,
      text(font: serif, weight: 700, size: 11pt, fill: cream-soft,
        str(number)))),
    text(font: serif, weight: 600, size: 14.5pt,
      fill: terracotta.darken(15%), heading(level: 2, title))))
}
#let note(body) = text(size: 7.8pt, body)
#let badge(x, y, number, fill: limone, colour: ink) = figure-at(x - 1.9,
  y - 1.9, circle(radius: 1.9mm, fill: fill, align(center + horizon,
    text(weight: 700, size: 6.8pt, fill: colour, str(number)))))
#let rust = terracotta.darken(15%)
#let bom = "https://wgdmodular.de/module/bom/83/"

The small parts on the back are already soldered. You solder the LED, the
sockets for the Daisy, the power header, the buttons, the pots and the jacks.
Keep to the order of the steps, because some joints are out of reach once the
next part is on. Read the whole chapter before you start.

#block(height: 72mm, width: 100%, above: 4mm, below: 4mm, {
  figure-at(0, 0, image("assets/build-parts.svg", width: 148mm))
  let part(x, y, width, count, name, body) = figure-at(x, y,
    block(width: width * 1mm, {
      set par(leading: 0.5em)
      text(size: 7.4pt, weight: 600)[#count × #name]
      linebreak()
      text(size: 6.6pt, fill: ink-soft, body)
    }))
  part(21.5, 26, 50, 1, [Daisy Seed], [with pins soldered on])
  part(76.7, 26, 50, 2, [Socket 1 × 20], [surface mount, 2.54 mm])
  part(21.1, 50.6, 46, 4, [Pot B10K], [Alpha 9 mm, upright])
  part(68.8, 50.6, 50, 6, [Jack PJ301M-12], [Thonkiconn, 3.5 mm])
  part(29, 60.4, 22, 1, [LED], [WS2812B])
  part(71, 60.4, 24, 2, [Button], [6 × 6 × 13 mm])
  part(108.6, 60.4, 23, 1, [Header], [2 × 5, no shroud])
})

These are the parts at their actual size. You also need the board, the front
panel, the nuts that come with the pots and jacks, four knobs and a 10-pin
ribbon cable. The #link(bom)[bill of materials] on wgdmodular.de lists where
to buy them.

#pagebreak()
== Tools

- A soldering iron with a fine tip, at about 330~°C for leaded solder
  or 360~°C for lead-free
- Thin solder with a flux core, 0.5 to 0.8 mm, and some extra flux for the
  LED and the sockets
- Tweezers and flush cutters
- A multimeter, for one check before the first power-up
- Nut drivers for the pots and jacks. Pliers slip and scratch the panel.

== Before you start

The *front* of the board shows the outlines of the pots, jacks and buttons.
The *back* is the side with all the small parts on it.

Solder only one joint on a part first and check that the part sits straight.
If not, melt the joint and push the part into place. Once all joints are
soldered, it will not move any more.

#block(height: 74mm, width: 100%, above: 5mm, below: 4mm, {
  figure-at(0, 0, image("assets/build-map.svg", width: 148mm))
  for (y, side) in ((0.6, [Front]), (38.1, [Back])) {
    figure-at(15, y, tag[← Top])
    figure-at(54, y, box(width: 40mm, align(center, tag(side))))
    figure-at(93, y, box(width: 40mm, align(right, tag[Bottom →])))
  }
  for (number, x, y) in (
    (1, 90.5, 20.4), (2, 105.4, 66.4), (2, 105.4, 50), (3, 56.1, 52.2),
    (4, 78.7, 27.7), (4, 78.6, 12.6),
    (5, 25.1, 27.7), (5, 25.1, 12.6), (5, 45.9, 27.7), (5, 45.9, 12.7),
    (5, 64.8, 27.7), (5, 64.9, 12.7), (5, 107.5, 27.7), (5, 107.6, 12.6),
    (5, 124.8, 27.7), (5, 124.8, 12.6),
  ) { badge(x, y, number, fill: terracotta, colour: cream-soft) }
})

Solder the parts in this order: the LED *1*, the sockets for the Daisy *2*,
the power header *3*, the buttons *4*, then the pots and jacks *5*.

#pagebreak()
#step(1)[LED]

Solder the LED first, while nothing else is in the way on the front. Keep the
iron on each joint only briefly, too much heat damages the LED.

#block(height: 146mm, width: 100%, above: 3mm, below: 0mm, {
  figure-at(0, 0, image("assets/build-led.svg", width: 148mm))
  figure-at(15, 0.6, tag[Front])
  figure-at(101, 4.2, block(width: 32mm, callout(fill: rust)[Find the
    mark][One corner of the LED is cut off or has a dot. It is small and
    often white on white, so tilt the LED in the light.]))
  figure-at(62, 102.4, block(width: 71mm, callout(fill: rust)[Which way
    round][The marked corner goes to the cut corner of the white outline.
    Ignore the printed 1, some makers number the pads differently.]))
  for (k, body) in ([Put flux on all four pads and tin one of them.],
      [Melt the solder, slide the LED in and hold it until the joint sets.],
      [If it sits flat and straight, solder the other three.]).enumerate() {
    let x = 15 + k * 40.35
    badge(x + 2.6, 120.8, k + 1)
    figure-at(x, 140, block(width: 37.3mm, par(leading: 0.5em,
      text(size: 7pt, body))))
  }
})

#pagebreak()
#step(2)[Sockets for the Daisy]

The Daisy plugs into two sockets on the back. *Leave it plugged in* while you
solder, it keeps the sockets in line. If they end up slightly off, the Daisy
will not fit any more.

#plaque(colour: terracotta, inset: 3mm)[
  #set text(size: 8pt)
  If your Daisy came without pins, plug the long ends of the pins into the two
  sockets, lay the Daisy on top with its parts facing up and solder the pins
  to it. The sockets keep them straight.
]

#block(height: 59mm, width: 100%, above: 5mm, below: 4mm, {
  figure-at(0, 0, image("assets/build-stack.svg", width: 148mm))
  figure-at(15, 45.6, block(width: 57mm, callout(fill: rust)[Put together][The
    sockets go on the pins of the Daisy, their feet toward the board.]))
  figure-at(75.5, 45.6, block(width: 57mm, callout(fill: rust)[No gaps][The
    Daisy is pushed all the way in and every foot lies on the board.]))
})

+ Push both sockets onto the Daisy's pins as far as they go. They fit either
  way round.
+ Lay the board on a soft cloth with the back facing up and set the Daisy with
  its sockets on it. The USB connector goes to the end where _USB_ is
  printed, toward the top of the module.
+ Move it until every foot lies on its pad, then solder the four feet marked
  *1* to *4* on the next page, two on each socket.
+ Check from all sides that every foot is on its pad and both sockets sit
  flat. If not, melt the joints again and correct it now.
+ Solder the rest of the outer feet. Then ease the Daisy out, a little at
  each end in turn, and solder the inner feet.

#pagebreak()
#block(above: 0mm, below: 2mm, text(font: serif, weight: 600, size: 12pt,
  fill: rust)[Where to start])

#block(height: 128mm, width: 100%, above: 2mm, below: 4mm, {
  figure-at(0, 0, image("assets/build-sockets.svg", width: 148mm))
  figure-at(21, 0.6, tag[Back])
  badge(17.6, 69.5, 1)
  badge(17.6, 110.2, 3)
  badge(53.6, 72.1, 2)
  badge(53.6, 112.7, 4)
  figure-at(62, 52.4, block(width: 71mm, callout(fill: rust)[Outer feet
    first][Every second foot points outward. You can reach these with the
    Daisy plugged in. Solder the inner ones once it is out.]))
  figure-at(62, 116.2, block(width: 71mm, callout(fill: rust)[Keep these holes
    free][The buttons go there later. The second foot of the right socket
    carries +12 V, so check it for bridges.]))
})

Use a little flux. Heat foot and pad together and add solder until it flows
along the foot. When all 40 feet are done, check that the Daisy still fits,
then take it out again for the next steps.

#pagebreak()
#step(3)[Power header]

The power header goes on the back with its long pins up and is soldered from
the front. Use one *without a shroud*, a shroud would cover the print on the
board.

#block(height: 126mm, width: 100%, above: 4mm, below: 0mm, {
  figure-at(0, 0, image("assets/build-header.svg", width: 148mm))
  figure-at(21, 0.6, tag[Back])
  figure-at(62, 49.4, block(width: 71mm, callout(fill: rust)[One pin
    first][The header fits either way round. Solder one pin, check that it
    sits flat, then solder the other nine.]))
  figure-at(62, 68.2, block(width: 71mm, callout(fill: rust)[Jumper JP1
    (optional)][On the left edge of the front. Bridge it before the panel goes
    on.]))
  figure-at(62, 82.4, tag[Front])
  figure-at(62, 115.9, block(width: 33mm, note[*Open.* IN L and IN R are two
    separate inputs.]))
  figure-at(99, 115.9, block(width: 34mm, note[*Bridged.* IN L also feeds IN R
    while IN R is unplugged.]))
})

#pagebreak()
#step(4)[Buttons]

The holes in the panel are 3.5 mm wide, about the same as the stem of the
button. A tilted button rubs on the panel or gets stuck, and it is hard to
straighten once all four legs are soldered. Before you solder, push both buttons
through the panel holes to check the fit.

#block(height: 118mm, width: 100%, above: 4mm, below: 3mm, {
  figure-at(0, 0, image("assets/build-buttons.svg", width: 148mm))
  figure-at(15, 34.2, block(width: 56mm, callout(fill: rust)[One short
    leg][The circled leg of SW2 (B2 on the panel) comes out right beside a
    socket and can hit it.]))
  figure-at(75.5, 34.2, block(width: 57mm, callout(fill: rust)[Trim it
    first][Cut it to about 1.5 mm below the button and bend the rest
    straight.]))
  figure-at(15, 104.8, block(width: 56mm, callout(fill: verde.darken(15%))[
    Flat][The button sits on the board and the stem is straight.]))
  figure-at(75.5, 104.8, block(width: 57mm, callout(fill: stripe)[Tilted][One
    side is raised and the stem rubs on the panel.]))
})

Press the button in until it sits flat. If another leg touches something on
the back, trim it too. Solder one leg *from the front*, on the back the
sockets are in the way. Look at the button from two sides at eye level. If
you see a gap, press it down and melt the joint again. When it sits flat,
solder the other three legs.

#pagebreak()
#step(5)[Pots and jacks]

Pots and jacks go in from the front and are soldered from the back. Put the
panel on before you solder, so everything lines up.

#block(height: 118mm, width: 100%, above: 3mm, below: 2mm, {
  figure-at(0, 0, image("assets/build-front.svg", width: 148mm))
  figure-at(15, 0.6, tag[Front])
  figure-at(50.5, 0.6, tag[Back])
  figure-at(87, 58.4, block(width: 46mm, callout(fill: rust)[No gaps][Every part
    sits flat on the board.]))
  figure-at(87, 71.4, tag[P1 from the back])
  figure-at(87, 102.6, block(width: 46mm, callout(fill: rust)[Check for
    bridges][The legs of P1 sit right above the voltage regulator. At OUT R, a
    jack leg sits close to a small capacitor.]))
  figure-at(80.6, 5.0, text(size: 6.4pt, weight: 700, fill: rust)[P1])
  figure-at(52.6, 115.2, text(size: 6.4pt, weight: 700, fill: rust)[OUT R ↑])
})

+ Put in all jacks and pots, but *do not solder yet*. Snap off the small tab
  beside the thread of a pot if it has one.
+ Lay the panel on and screw the nuts on by hand. Press both buttons. They
  should click and come back up. If one rubs, shift the panel a little.
+ Tighten the nuts. Solder one joint on each part, check again for gaps, then
  do the rest. The big lugs of the pots take longer to heat up.

#pagebreak()
#step(6)[Check and power up]

#block(height: 48mm, width: 100%, above: 1mm, below: 3mm, {
  figure-at(0, 0, image("assets/build-module.svg", width: 148mm))
  figure-at(15, 12, tag[Top])
  figure-at(110, 12, box(width: 23mm, align(right, tag[Bottom])))
  figure-at(44.6, 37.6, block(width: 28mm, align(center, note[Power header])))
  figure-at(78, 42.4, block(width: 46mm, align(center, note[Daisy, USB toward
    the top])))
})

+ Look over all joints in good light and clean off the flux. Keep the
  cleaner out of the pots, jacks and buttons.
+ Leave the Daisy out and set the multimeter to continuity. Hold one probe on
  one of the six ground pins in the middle of the power header. Touch the
  other to the two pins on the left end, the two on the right end, the second
  foot of the right socket and the left end of diode D2. *None of them may
  beep* for longer than a moment.
+ Plug in the Daisy with its USB connector toward the top. Check that every
  pin is in its socket.
+ #let pg(target) = context counter(page).at(target).first()
  #link(<flashing>)[Flash] the #link(label("hardware-test"))[Hardware Test]
  (page #pg(label("hardware-test"))). Unplug USB,
  #link(<power>)[connect the ribbon cable] (page #pg(<power>)) and switch on.

The LED runs through red, green, blue and white. After that, B1 steps through
P1 to P4 and the two CV inputs, and the LED gets brighter as the value goes
up. B2 switches the outputs between the audio inputs and two test tones. If
everything works, put the knobs on and flash a firmware.

#table(columns: (auto, 1fr),
  table.header([Problem], [What to do]),
  [LED stays dark], [It needs power from the case, USB alone is not enough.
    Check the ribbon cable, then the marked corner of the LED and its four
    joints.],
  [Daisy not found over USB], [Try another USB cable, some only charge. Then
    hold *BOOT*, tap *RESET* and try again.],
  [A pot or jack does nothing], [Check its joints and those of the Daisy
    sockets. Go over bad ones again with a little flux and solder.],
  [A button sticks], [Loosen the nuts, shift the panel and tighten them
    again.],
)
]

// -------------------------------------------------------------- flashing

#themed(teal)[
= Flashing a firmware <flashing>

The quickest way to change the firmware is the web flasher, which runs in
your browser and needs nothing installed.

#let flasher = "wgd-modular.github.io/carciofo-firmware"
+ Open #link("https://" + flasher + "/", flasher) in Google Chrome or
  Microsoft Edge. Safari and Firefox do not support WebUSB, which the
  flasher needs.
+ Connect the Daisy Seed on the back of the module to your computer with a
  USB cable.
+ Hold the *BOOT* button on the Daisy Seed and tap *RESET* to enter the
  bootloader, then press *Connect* on the page and pick the device.
+ Choose a firmware and press *Flash*. It takes a few seconds, after which
  the module restarts with the new firmware.

The flasher always offers the firmwares of the latest release, together
with their controls. It can also flash a `.bin` file of your own, for
example one you built yourself.

The Daisy Seed comes in two versions: with 65 MB of memory, or as a cheaper
1 MB version that leaves out the 64 MB memory chip. Most firmwares run on
both. Those that hold long stretches of audio, like delays and reverbs, need
the 65 MB Seed, and the flasher marks them#(if data.firmwares.any(fw =>
fw.seeds != none) [, as does each firmware chapter]). On a 1 MB Seed they
do not run; flash another firmware the same way as always.

== Building from source

The firmwares are open source and live in the
#link("https://github.com/" + data.repo)[carciofo-firmware] repository on
GitHub. Everything needed to build them is managed by
#link("https://pixi.sh")[pixi]:

```sh
git clone --recursive https://github.com/wgd-modular/carciofo-firmware
cd carciofo-firmware
pixi run build doppio
```

This builds a single firmware into `src/doppio/build/doppio.bin`. Leave
out the name to build all of them, and `pixi run manual` builds this
manual.
]

// ------------------------------------------------------------- firmwares

#let colour-of(fw) = accents.at(calc.rem(
  data.firmwares.position(other => other.id == fw.id), accents.len()))
#let seeds-of(fw) = if fw.seeds == none { none } else if fw.seeds.len() > 1 [
  1 MB and 65 MB] else [#fw.seeds.first().replace("MB", " MB") only]
#let instruments = data.firmwares.filter(fw => not fw.tool)
#let tools = data.firmwares.filter(fw => fw.tool)

#themed(verde)[
= Firmwares

#let count = instruments.len()
#let words = ("No", "One", "Two", "Three", "Four", "Five", "Six", "Seven",
  "Eight", "Nine", "Ten", "Eleven", "Twelve")
#(if count < words.len() { words.at(count) } else { str(count) })
#(if count == 1 [firmware turns] else [firmwares turn]) the Carciofo into an
instrument or effect. Each has its own chapter with all of its controls#(
  if tools.len() > 0 [, followed by the firmware for checking a freshly built
  module]).

#let entry(fw) = {
  let colour = colour-of(fw)
  block(below: 4.2mm, breakable: false, grid(
    columns: (1fr, 8mm), column-gutter: 3mm,
    {
      text(font: serif, weight: 600, size: 11pt, fill: colour.darken(10%),
        link(label(fw.id), fw.title))
      if fw.seeds != none and fw.seeds.len() == 1 {
        h(2mm)
        text(size: 7pt, weight: 600, fill: colour,
          [#fw.seeds.first().replace("MB", " MB") Seed])
      }
      linebreak()
      text(size: 8.3pt, fill: ink-soft, fw.summary)
    },
    align(right, text(font: serif, weight: 600, size: 11pt, fill: colour,
      context str(counter(page).at(label(fw.id)).first()))),
  ))
}

#v(3mm)
#for fw in instruments { entry(fw) }

#if tools.len() > 0 {
  v(3mm)
  block(below: 3mm, text(size: 7pt, weight: 600, tracking: 0.14em,
    fill: verde, upper[For builders]))
  for fw in tools { entry(fw) }
}
]

#for fw in data.firmwares {
  let colour = colour-of(fw)
  themed(colour, {
    eyebrow.update(if fw.tool [For builders] else [Firmware])
    [#heading(level: 1, fw.title) #label(fw.id)]

    let key(body) = text(weight: 600, fill: colour, body)
    let rows = ()
    if fw.history != none {
      let h = fw.history
      let people = h.authors.map(a => {
        if a.login == none { a.name } else if a.login == a.name {
          link("https://github.com/" + a.login, "@" + a.login)
        } else {
          [#a.name (#link("https://github.com/" + a.login, "@" + a.login))]
        }
      })
      rows += (
        key[By], people.join(", "),
        key[Added], month(h.added),
        key[Last change], [#month(h.updated) in #link("https://github.com/"
          + data.repo + "/commit/" + h.commit, raw(h.commit))],
        key[Source], link("https://github.com/" + data.repo + "/tree/main/"
          + fw.path, raw(fw.path)),
      )
    }
    if fw.seeds != none { rows += (key[Daisy Seed], seeds-of(fw)) }
    if rows.len() > 0 {
      block(below: 5mm, {
        set text(size: 7.5pt, fill: ink-soft)
        show raw: set text(size: 7.5pt)
        grid(columns: (auto, 1fr), column-gutter: 3mm, row-gutter: 1.6mm,
          ..rows)
      })
    }

    if fw.intro != "" { markdown(fw.intro, base: fw.path) }

    for section in fw.sections {
      heading(level: 2, section.title)
      if lower(section.title) == "controls" {
        plaque(colour: colour, markdown(section.body, base: fw.path))
      } else {
        markdown(section.body, base: fw.path)
      }
    }
  })
}

// ------------------------------------------------------------ back cover

#page(margin: 0pt, header: none, footer: none, fill: cream-soft)[
  #tiled-head(tiles-end)
  #foot(text(size: 8pt, fill: cobalt,
    link("https://github.com/" + data.repo, "github.com/" + data.repo)))
  #place(top + left, dx: 3 * cell, dy: 6 * cell, block(width: 8 * cell,
    block(height: 6 * cell, fill: cream-soft, radius: 5mm,
      stroke: 2pt + cobalt, inset: 1.6mm,
      block(width: 100%, height: 100%, radius: 3.6mm, stroke: 1pt + limone,
        inset: (x: 7mm), align(center + horizon, {
          image("assets/mark.svg", width: 11mm)
          v(2mm)
          text(font: serif, size: 15pt, weight: 600,
            fill: cobalt-deep)[wgd modular]
          v(2mm)
          set text(size: 7.5pt, fill: ink-soft)
          [The firmwares and this manual are open source under the MIT
            license. Fraunces and Work Sans are licensed under the SIL Open
            Font License.]
        })))))
]
