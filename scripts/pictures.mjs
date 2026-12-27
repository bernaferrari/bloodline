// Frames the app's own renders as windows, and joins replay frames into one animation.
//   node pictures.mjs window IN.png OUT.webp
//   node pictures.mjs animation FOLDER OUT.webp [frame-ms]
import { readdirSync } from 'node:fs'
import { join } from 'node:path'
import sharp from 'sharp'

const [, , mode, source, target, delay = '100'] = process.argv
const svg = (w, h, body) => Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}">${body}</svg>`)

// `s` is pixels per point. macOS draws these buttons itself, so a render leaves room for them.
async function window_(file, s) {
    const width = Math.round(1440 * s)
    const image = sharp(file).resize({ width })
    const { height } = await image.clone().toBuffer({ resolveWithObject: true }).then((r) => r.info)
    const r = 12 * s
    const lights = ['#ff5f57', '#febc2e', '#28c840']
        .map((fill, i) => `<circle cx="${(23 + i * 23) * s}" cy="${23 * s}" r="${6.5 * s}" fill="${fill}"/>`).join('')
    const edge = `<rect x="${s / 2}" y="${s / 2}" width="${width - s}" height="${height - s}" rx="${r}" fill="none" stroke="#8b8d98" stroke-opacity=".38" stroke-width="${s}"/>`
    const data = await image.composite([
        { input: svg(width, height, lights + edge) },
        { input: svg(width, height, `<rect width="${width}" height="${height}" rx="${r}" fill="#fff"/>`), blend: 'dest-in' },
    ]).png().toBuffer()
    return { data, width, height }
}

if (mode === 'window') {
    const s = 1.6
    const { data, width, height } = await window_(source, s)
    const pad = Math.round(40 * s)
    const w = width + pad * 2
    const h = height + pad * 2
    const shadow = svg(w, h, `<defs><filter id="b" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="${15 * s}"/></filter></defs>
        <rect x="${pad}" y="${pad + 9 * s}" width="${width}" height="${height}" rx="${12 * s}" fill="#000" fill-opacity=".42" filter="url(#b)"/>`)
    await sharp(shadow).composite([{ input: data, left: pad, top: pad }]).webp({ quality: 90, alphaQuality: 90, effort: 6 }).toFile(target)
} else if (mode === 'animation') {
    const files = readdirSync(source).filter((name) => name.endsWith('.png')).sort()
    const frames = await Promise.all(files.map(async (name) => (await window_(join(source, name), 0.75)).data))
    await sharp(frames, { join: { animated: true } }).webp({ quality: 84, effort: 5, loop: 0, delay: files.map((_, i) => (i === files.length - 1 ? 2200 : Number(delay))) }).toFile(target)
} else {
    console.error('usage: pictures.mjs window|animation SOURCE TARGET.webp')
    process.exit(2)
}
