const {test} = require('node:test');
const assert = require('node:assert/strict');
const detect = require('./detect.js');
test('browser activity reads only stop-control visibility; never text or location', () => {
  for (const [rects, action] of [[[], 'Using ChatGPT'], [[{}], 'Generating a response']]) {
    const button = new Proxy({getClientRects: () => rects}, {
      get(target, key) {
        if (key !== 'getClientRects') throw new Error('Unexpected element access: ' + String(key));
        return target[key];
      }
    });
    const doc = new Proxy({querySelector(selector) {
      assert.equal(selector, 'button[data-testid="stop-button"]');
      return button;
    }}, {
      get(target, key) {
        if (key !== 'querySelector') throw new Error('Unexpected document access: ' + String(key));
        return target[key];
      }
    });
    assert.deepEqual(detect(doc), {model:'', effort:'', action});
  }
  assert.deepEqual(detect({querySelector: () => null}), {model:'', effort:'', action:'Using ChatGPT'});
});