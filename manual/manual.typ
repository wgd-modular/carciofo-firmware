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
  [Firmware], [Changed over USB from the browser, see the next chapter],
)

#pagebreak(weak: true)

== Connecting power

The Carciofo is powered from the bus board of your case through a
#box[10-pin] ribbon cable, whose red edge carries −12 V. Hold the module with
its back towards you and the top up: the red stripe goes on the right of the
power header. At the other end it goes to the side of the bus board marked
−12 V.

// The back of the board drawn 1:1 from the KiCad files, with a magnified
// detail of the header. Positions are in millimetres from the left edge of
// the page and the top of the figure, as in assets/power.svg.
#let stripe = rgb("#b8382f")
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
    socket at the top is for flashing, see the next chapter.]))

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

// -------------------------------------------------------------- flashing

#themed(teal)[
= Flashing a firmware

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
