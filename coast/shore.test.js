import { expect, test } from 'bun:test';
import { coast } from './shore.js';

test('the wave front moves and stays ahead of the crest across a padded view', () => {
  const scene = coast(128, 96, 16, 12);
  scene.tide(0);
  const start = scene.front.slice();
  for (const time of [2.2, 4.4, 6.6, 8.8]) {
    scene.tide(time);
    expect(scene.front.every((y, i) => Number.isFinite(y) && y >= scene.crest[i])).toBe(true);
    expect(scene.wet.every(fraction => fraction >= 0 && fraction <= 1)).toBe(true);
    expect(scene.front).not.toEqual(start);
  }
});

test('the Canvas fallback renders the same pixels when returning to a given time', () => {
  const scene = coast(64, 128);
  // frame() reuses the pixel buffer between draws.
  const first = scene.frame(0).slice();
  expect(first).toHaveLength(64 * 128);
  expect(scene.frame(3)).not.toEqual(first);
  expect(scene.frame(0)).toEqual(first);
});
