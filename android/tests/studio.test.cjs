const assert = require('node:assert/strict')
const {test} = require('node:test')
const vm = require('node:vm')
const fs = require('node:fs')
const asset = name => fs.readFileSync(__dirname + '/../src/main/assets/' + name, 'utf8')

for (const [language, title, overview] of [['en', 'Displays', 'Overview'], ['ru', 'Мониторы', 'Обзор']]) {
    test('Device picker and demo controls in ' + language, () => {
        const nodes = {}
        const document = {
            querySelector: key => nodes[key] ??= {},
            querySelectorAll: () => []
        }
        vm.runInNewContext(asset('studio.js'), {
            schema: JSON.parse(asset('settings.json')), navigator: {language}, document,
            Android: {scan: () => JSON.stringify([['usb', '<MSI>']])},
            Image: class {}, getComputedStyle: () => ({getPropertyValue: () => ''}),
            setInterval() {}, localStorage: {getItem: () => null, setItem() {}}
        })
        const click = dataset => document.onclick({target: {closest: () => ({dataset})}})
        assert.equal(nodes.h1.textContent, title)
        assert.match(nodes['#page'].innerHTML, /&lt;MSI&gt;/)
        click({action: 'demo'})
        assert.equal(nodes.h1.textContent, overview)
        click({key: 'brightness', value: '60'})
        assert.match(nodes.footer.innerHTML, /data-action="apply"/)
        click({action: 'discard'})
        assert.equal(nodes.footer.innerHTML, '')
    })
}
