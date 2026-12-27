// Regenerate native formats from the editable source using @resvg/resvg-js 2.6.2.
// PNG-compressed ICO directory entries are supported on Windows Vista and later.
const fs = require('node:fs')
const path = require('node:path')
const { Resvg } = require('@resvg/resvg-js')
const assets = path.join(__dirname, '../assets')
const svg = fs.readFileSync(path.join(assets, 'bloodline.svg'))
function raster(width) {
    return new Resvg(svg, { fitTo: { mode: 'width', value: width } }).render().asPng()
}
fs.writeFileSync(path.join(assets, 'bloodline.png'), raster(1024))
const sizes = [16, 20, 24, 32, 40, 48, 64, 128, 256]
const directory = Buffer.alloc(6 + 16 * sizes.length)
directory.writeUInt16LE(1, 2)
directory.writeUInt16LE(sizes.length, 4)
let offset = directory.length
const images = sizes.map((size, i) => {
    const image = raster(size)
    const start = 6 + 16 * i
    directory[start] = directory[start + 1] = size % 256
    directory.writeUInt16LE(1, start + 4)
    directory.writeUInt16LE(32, start + 6)
    directory.writeUInt32LE(image.length, start + 8)
    directory.writeUInt32LE(offset, start + 12)
    offset += image.length
    return image
})
fs.writeFileSync(path.join(assets, 'bloodline.ico'), Buffer.concat([directory, ...images]))
