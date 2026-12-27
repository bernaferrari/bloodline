// Prepare both Windows executables before signing. The desktop must not
// flash a console when launched from Explorer. The CLI keeps its console.
const fs = require('node:fs')
const { NtExecutable, NtExecutableResource, Data, Resource } = require('../out/icon-tools/node_modules/resedit')
const icons = Data.IconFile.from(fs.readFileSync('assets/bloodline.ico')).icons.map(item => item.data)
const language = {lang:1033, codepage:1200}
const version = fs.readFileSync('VERSION','utf8').trim()
if (!/^\d+\.\d+\.\d+$/.test(version)) throw Error('Invalid release version')
for (const name of ['lizard.exe','gg.exe']) {
    const path = 'out/' + name
    const exe = NtExecutable.from(fs.readFileSync(path))
    const desktop = name === 'lizard.exe'
    exe.newHeader.optionalHeader.subsystem = desktop ? 2 : 3
    const resources = NtExecutableResource.from(exe)
    Resource.IconGroupEntry.replaceIconsForResource(resources.entries, 101, language.lang, icons)
    const info = Resource.VersionInfo.createEmpty()
    info.lang = language.lang
    info.setFileVersion(version, language.lang)
    info.setProductVersion(version, language.lang)
    info.setStringValues(language, {
        ProductName: 'Bloodline',
        FileDescription: desktop ? 'Bloodline' : 'Bloodline Git CLI',
        OriginalFilename: name,
        InternalName: desktop ? 'Bloodline' : 'gg'
    })
    info.outputToResourceEntries(resources.entries)
    resources.outputResource(exe)
    const output = exe.generate()
    const check = NtExecutable.from(output)
    const entries = NtExecutableResource.from(check).entries
    const meta = Resource.VersionInfo.fromEntries(entries).find(item => item.lang === language.lang)
    if (check.newHeader.optionalHeader.subsystem !== (desktop ? 2 : 3) ||
        !entries.some(entry => entry.type === 14 && entry.id === 101) ||
        meta?.getStringValues(language).ProductName !== 'Bloodline') {
        throw Error('Missing Bloodline executable metadata for ' + name)
    }
    fs.writeFileSync(path, Buffer.from(output))
}
