// Offline authoring only. Run node tools/build_cursor_transitions.cjs with Playwright
// and Chrome installed. The game ships the PNG, it never runs Node or a browser.
// Same painted compass and folding mechanism as the approved П5 and А9 sheets.
const fs = require('node:fs')
const path = require('node:path')
const { chromium } = require('playwright')

async function render(src) {
  const source = new Image()
  source.src = src
  await source.decode()
  if (source.width !== 256 || source.height !== 256) throw Error('Expected the 256 px compass')

  const PI = Math.PI, TAU = 2*PI
  const rad = x => x*PI/180
  const unit = x => Math.min(1, Math.max(0, x))
  const mix = (a, b, t) => a + (b-a)*t
  const ease = x => unit(x)**2*(3-2*unit(x))
  const tex = (w, h = w) => Object.assign(document.createElement('canvas'), {width: w, height: h})
  let finish, normal, ctx, collar
  const res = 1.5, dim = 464

  function assemble() {
    normal = tex(256); finish = tex(256)
    const c = normal.getContext('2d')
    c.drawImage(source, 0, 0)
    const rgba = c.getImageData(0, 0, 256, 256), d = rgba.data
    for (let i = 0; i < d.length; i += 4) {
      d[i] = d[i]*1.21; d[i + 1] = d[i + 1]*1.075; d[i + 2] = d[i + 2]*.86
    }
    finish.getContext('2d').putImageData(rgba, 0, 0)
    // The original three plates project into the rim. Use the seam halfway
    // between two of them for the area exposed when each bearing slides off.
    collar = tex(256)
    const rc = collar.getContext('2d')
    rc.translate(128, 154); rc.drawImage(finish, -128, -154)
    for (let i = 0; i < 3; i++) {
      rc.save(); rc.rotate(i*TAU/3)
      rc.beginPath(); rc.arc(0, 0, 53, -PI/2-.276, -PI/2 + .276)
      rc.arc(0, 0, 26, -PI/2 + .276, -PI/2-.276, true); rc.closePath()
      rc.clip(); rc.rotate(PI/3); rc.clearRect(-60, -60, 120, 120); rc.drawImage(finish, -128, -154)
      rc.restore()
    }
  }

  function at(x, y, r, fn) {
    ctx.save(); ctx.translate(x, y); ctx.rotate(r); fn(); ctx.restore()
  }
  const tr = (a, r) => [Math.sin(a)*r, -Math.cos(a)*r]

  function ring() {
    at(0, 0, 0, () => {
      ctx.beginPath(); ctx.arc(0, 0, 51.25, 0, TAU); ctx.clip(); ctx.drawImage(collar, -128, -154)
    })
  }

  function pivot(x, y, a, s = 1) {
    at(x, y, a, () => {
      ctx.scale(s, s)
      // Top cross-bar and its original rivet, cut around the foot of the fork.
      ctx.beginPath(); ctx.moveTo(-29, -3); ctx.lineTo(-11, -3); ctx.lineTo(-10, -11)
      ctx.lineTo(10, -11); ctx.lineTo(11, -3); ctx.lineTo(29, -3); ctx.lineTo(29, 8)
      ctx.lineTo(11, 8); ctx.lineTo(10, 17); ctx.lineTo(-10, 17); ctx.lineTo(-11, 8); ctx.lineTo(-29, 8); ctx.closePath()
      ctx.clip(); ctx.drawImage(finish, -128, -99)
    })
  }

  function grip(x, y, a, len, w = 1) {
    at(x, y, a, () => {
      ctx.scale(w, 1)
      const top = Math.min(65, len)
      if (len > 65) {
        ctx.drawImage(finish, 104, 75, 48, 20, -24, -len + top-8, 48, len-top + 10)
      }
      ctx.drawImage(finish, 104, 30, 48, 68, -24, -len-2, 48, top + 4)
    })
  }

  // The curved arms on А9 use the same metal, holes and shading as П5.
  // Profile entries are the distance along the arm and both edges in texels.
  const profile = [[0, -16, 18], [.26, -18, 20], [.45, -19, 22], [.59, -21, 20],
    [.71, -23, 15], [.81, -27, 6], [.91, -33, -9], [1, -42, -40]]

  // Preserve the dark engraved lines and leave the rivets in bare brass.
  function dye(src) {
    const c = tex(256), g = c.getContext('2d')
    g.drawImage(src, 0, 0)
    const im = g.getImageData(0, 0, 256, 256), px = im.data
    for (let i = 0; i < px.length; i += 4) {
      if (!px[i + 3])continue
      const l = (px[i]*.32 + px[i + 1]*.55 + px[i + 2]*.13)/224
      const y = Math.floor(i/1024), x = i/4%256, r = Math.hypot(x-128, y-154)
      const isEdge = src === collar ? r > 43 || r < 32 : x < 116 || x > 139
      const pin = src === finish && y > 89 && y < 110
      const hi = [255, 201, 154], edge = isEdge ? hi : [212, 36, 57]
      for (let j = 0; j < 3; j++) {
        const v = l < .55 ? px[i + j]*.9 : mix(l*edge[j], hi[j], Math.max(0, l-1)*.7)
        px[i + j] = mix(v, px[i + j], pin ? .9 : .06)
      }
    }
    g.putImageData(im, 0, 0)
    return c
  }

  assemble()
  const redBrass = dye(finish), redHub = dye(collar)

  // Map each horizontal strip of the painted stem to the curved inner and outer edges.
  function strokeArm(amount) {
    const D = 3, plate = tex(144*D, 184*D), h = plate.getContext('2d'), full = h.createImageData(plate.width, plate.height)
    const raw = tex(58*D, 148*D), orig = ctx
    ctx = raw.getContext('2d')
    ctx.scale(D, D); ctx.translate(29, 4); ctx.scale(1, -1)
    grip(0, 0, 0, 140, .84)
    const painted = ctx.getImageData(0, 0, raw.width, raw.height).data
    ctx = orig
    const reach = mix(140, 155, amount)
    let seg = 1
    for (let y = 0; y < plate.height; y++) {
      const t = (y/D-3)/reach
      if (t > 1.003)continue
      while (seg < profile.length-1 && t > profile[seg][0])seg++
      const from = profile[seg-1], to = profile[seg]
      const u = unit((t-from[0])/(to[0]-from[0]))
      const left = mix(-18, mix(from[1], to[1], u), amount), right = mix(18, mix(from[2], to[2], u), amount)
      for (let x = 0; x < plate.width; x++) {
        const n = (x/D-74-left)/(right-left)
        if (n<-.16 || n > 1.16)continue
        const sx = Math.round((29 + (n-.5)*36)*D), sy = Math.round((4 + t*140)*D)
        const si = (sy*raw.width + sx)*4, oi = 4*(y*plate.width + x)
        if (!painted[si + 3])continue
        full.data[oi + 3] = painted[si + 3]
        const lum = (painted[si]*.32 + painted[si + 1]*.55 + painted[si + 2]*.13)/224
        const tone = n < .39 ? [212, 34, 46] : n > .83 ? [255, 255, 217] : [255, 223, 174]
        for (let j = 0; j < 3; j++) {
          const ink = lum < .48 ? painted[si + j]*.85 : lum*tone[j]
          full.data[oi + j] = mix(painted[si + j], ink, amount*.945)
        }
      }
    }
    h.putImageData(full, 0, 0)
    return plate
  }

  function prong(len, w, amount) {
    if (!amount) return grip(0, 0, 0, len, w)
    const plate = strokeArm(amount)
    ctx.save(); ctx.scale(w/.84, -len/140)
    ctx.drawImage(plate, -74, -3, 144, 184)
    ctx.restore()
  }

  // Phase offsets separate the slide up the shaft and the lock at the tip.
  function pointer(t, arena) {
    const heat = ease((t-.39)/.48), degrees = arena ? 78 : 70
    const ivory = finish, hub = collar

    const u = ease(t/.79), v = ease((t-.12)/.88), close = ease((t-.45)/.55)
    const b = rad(degrees*.5), k = 1-.23*u, rim = 55*k
    const length = mix(122, 177, u) + 21*close
    const barTop = length-mix(0, 15/Math.sin(b), v)
    grip(0, -rim, 0, barTop-rim, 1-.275*u)
    if (arena && heat > 0) {
      finish = redBrass; collar = redHub
      ctx.save(); ctx.globalAlpha *= heat
      grip(0, -rim, 0, barTop-rim, 1-.275*u)
      ctx.restore(); finish = ivory; collar = hub
    }
    const tint = ease((t-.58)/.32), sideAngle = mix(rad(120), PI-b, v)
    const edgeAngle = mix(rad(120), rad(13), u)
    const bases = []
    for (let s of [-1, 1]) {
      const [x, y] = tr(s*edgeAngle, rim)
      const Y = mix(y, -length, close), X = x*(1-close)
      ctx.save()
      ctx.scale(s, 1); ctx.translate(Math.abs(X), Y)
      ctx.beginPath(); ctx.rect(-64*(1-tint)-.42, -75*(1-tint), 360, 392); ctx.clip()
      ctx.rotate(-(PI-sideAngle))
      ctx.translate(-17.7*close, -2*close)
      ctx.scale(1, -1)
      const len = 67 + 73*v
      prong(len, 1-.16*v, arena ? heat : 0)
      ctx.restore()
      bases.push([X, Y, s*edgeAngle])
    }
    at(0, 0, 0, () => {ctx.scale(k, k); ring()})
    pivot(0, -rim, 0, k)
    if (arena && heat > 0) {
      finish = redBrass; collar = redHub
      ctx.save(); ctx.globalAlpha *= heat
      at(0, 0, 0, () => {ctx.scale(k, k); ring()})
      pivot(0, -rim, 0, k)
      ctx.restore(); finish = ivory; collar = hub
    }
    if (tint < 1) {
      ctx.save(); ctx.globalAlpha *= 1-tint
      for (const [x, y, r] of bases)pivot(x, y, r, 1-.44*close)
      ctx.restore()
    }
    if (tint > 0) {
      ctx.save(); ctx.globalAlpha *= tint
      const joint = -length + 20/Math.sin(b)
      at(0, joint, 0, () => {ctx.drawImage(finish, 118, 89, 20, 25, -10, -11, 20, 25)})
      ctx.restore()
    }
  }

  const atlas = tex(896), out = atlas.getContext('2d')
  out.imageSmoothingQuality = 'high'

  // 8 by 8 tiles, origin (56,72). Frame zero is the neutral cursor in Godot.
  // The neutral pose, 32 frames to each fully locked pointer and their timing
  // are independent of the bearing of a particular route.
  for (let index = 0; index < 64; index++) {
    const p = (index%32 + 1)/32
    const c = tex(res*dim)
    ctx = c.getContext('2d')
    ctx.translate(c.width/2, c.height/2); ctx.scale(res, res)
    ctx.imageSmoothingQuality = 'high'
    ctx.translate(0, 26*(1-ease(p)))
    pointer(p, index >= 32)
    if (p < .19) {
      ctx.globalAlpha = 1-ease(p/.19); ctx.drawImage(normal, -128, -154)
    }
    const ready = tex(c.width); ctx = ready.getContext('2d')
    const grow = 3.85*res*ease(p/.42)
    for (let i = 0; i < 8; i++) {
      const [x, y] = tr(i*PI/4, grow)
      ctx.drawImage(c, x, y)
    }
    ctx.globalCompositeOperation = 'source-in'; ctx.fillStyle = '#211320ef'; ctx.fillRect(0, 0, c.width, c.height)
    ctx.globalCompositeOperation = 'source-over'; ctx.drawImage(c, 0, 0)
    const x = index%8*112, y = (index>>3)*112
    out.save()
    out.translate(x, y)
    out.beginPath(); out.rect(0, 0, 112, 112); out.clip()
    out.translate(56, 72); out.scale(.3125, .3125)
    out.shadowColor = 'rgba(25, 11, 15, .68)'
    out.shadowBlur = 2.7
    out.shadowOffsetY = 2
    out.drawImage(ready, -dim/2, -dim/2, dim, dim)
    out.restore()
  }
  // The blur leaves a few near-transparent black pixels inside the hub.
  // Keep the click centre transparent and check the gutter of every tile.
  const pixels = out.getImageData(0, 0, atlas.width, atlas.height)
  for (let i = 3; i < pixels.data.length; i += 4) {
    if (pixels.data[i] <= 2) pixels.data[i] = 0
    if (!pixels.data[i]) continue
    const x = (i >> 2) % 112, y = Math.floor(i / 4 / atlas.width) % 112
    if (!x || x === 111 || !y || y === 111) throw Error('Transition frame clipped')
  }
  out.putImageData(pixels, 0, 0)
  return atlas.toDataURL('image/png').split(',')[1]
}

async function build() {
  const root = path.join(__dirname, '..', 'godot', 'assets', 'ui')
  const src = fs.readFileSync(path.join(root, 'cursor_phase_compass.png'))
  const browser = await chromium.launch({channel: 'chrome', headless: true, args: ['--disable-gpu']})
  try {
    const page = await browser.newPage()
    const png = await page.evaluate(render, 'data:image/png;base64,' + src.toString('base64'))
    const target = path.join(root, 'cursor_transitions.png')
    const bytes = Buffer.from(png, 'base64')
    if (!fs.existsSync(target) || !bytes.equals(fs.readFileSync(target))) {
      fs.writeFileSync(target, bytes)
    }
  } finally {
    await browser.close()
  }
}
build().catch(e => {
  console.error(e)
  process.exitCode = 1
})
