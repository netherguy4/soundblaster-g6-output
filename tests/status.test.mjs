import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import test from 'node:test';

const load = async path => {
    const source = readFileSync(new URL(path, import.meta.url));
    return import(`data:text/javascript;base64,${source.toString('base64')}`);
};

const report = fields => JSON.stringify({
    api: 1,
    version: '0.4.0',
    connected: true,
    output: 'headphones',
    direct: false,
    error: null,
    ...fields,
});

for (const path of ['../extension/status.js', '../plasma/contents/code/status.mjs']) {
    const {parseStatus} = await load(path);

    test(`${path}: reads a working device`, () => {
        assert.deepEqual(parseStatus(`${report()}\n`), {
            outdated: false,
            connected: true,
            output: 'headphones',
            direct: false,
            error: '',
        });
    });

    test(`${path}: reads a missing device`, () => {
        const status = parseStatus(report({connected: false, output: null, direct: null}));
        assert.equal(status.outdated, false);
        assert.equal(status.connected, false);
        assert.equal(status.output, '');
        assert.equal(status.direct, null);
    });

    test(`${path}: keeps the device error`, () => {
        const status = parseStatus(report({output: null, direct: null, error: 'no reply'}));
        assert.equal(status.connected, true);
        assert.equal(status.output, '');
        assert.equal(status.error, 'no reply');
    });

    test(`${path}: flags another CLI release`, () => {
        for (const text of ['headphones\n', '', 'null', report({api: 2})]) {
            const status = parseStatus(text);
            assert.equal(status.outdated, true, text);
            assert.equal(status.connected, false, text);
        }
    });
}
