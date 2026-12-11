import assert from 'node:assert/strict'
import test from 'node:test'
import { gtx16Preset, hasGtx6GbPreset, isGtx16Gpu, supportsDlss } from '../src/gpu-profile.ts'

test('GTX laptop names select the non-DLSS path, RTX and unknown keep their path', () => {
  for (const gpu of ['NVIDIA GeForce GTX 1660 Ti', 'GeForce GTX 1660 SUPER', 'GTX 1650']) {
    assert.equal(isGtx16Gpu(gpu), true, gpu)
    assert.equal(supportsDlss(gpu), false, gpu)
  }
  for (const gpu of ['RTX 3060', 'AMD Radeon Graphics', 'Intel Arc A750', null]) {
    assert.equal(isGtx16Gpu(gpu), false)
  }
  assert.equal(supportsDlss('GTX 1080'), false)
  assert.equal(supportsDlss('NVIDIA GeForce RTX 2060'), true)
  assert.equal(supportsDlss(null), true)
  assert.equal(hasGtx6GbPreset('GTX 1660 Ti', 6 * 2 ** 30), true)
  assert.equal(hasGtx6GbPreset('GTX 1650', 4 * 2 ** 30), false)
  assert.equal(hasGtx6GbPreset('RTX 2060', 6 * 2 ** 30), false)
  assert.equal(hasGtx6GbPreset('GTX 1660 Ti', null), false)
})

test('6 GiB profile leaves headroom and disables incompatible/extra GPU features', () => {
  const { launch, settings } = gtx16Preset()
  assert.ok(launch.cardBudget < 6 * 1024)
  assert.ok(launch.streamBudget < launch.cardBudget)
  assert.ok(launch.subrenderWorkers >= 5 && launch.subrenderWorkers <= 8)
  assert.equal(launch.console, 'series-s')
  assert.equal(launch.useMfgUnlocker, false)
  assert.equal(launch.dlssInt8, 'off')
  assert.equal(settings.upscaler, 'fsr')
  assert.equal(settings.frame_generation, 'off')
  assert.equal(settings.ray_reconstruction, 'off')
  assert.equal(settings.texture_detail, '2 levels down')
  const changed = gtx16Preset()
  changed.settings.upscaler = 'dlss'
  assert.equal(gtx16Preset().settings.upscaler, 'fsr')
})
