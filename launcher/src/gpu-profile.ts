import type { LaunchOptions, Values } from './types'

export function isGtx16Gpu(gpu: string | null | undefined): boolean {
  return /\bGTX\s*16\d{2}\b/i.test(gpu ?? '')
}

export function hasGtx6GbPreset(gpu: string | null | undefined, vramBytes: number | null | undefined): boolean {
  const gib = (vramBytes ?? 0) / 2 ** 30
  return isGtx16Gpu(gpu) && gib >= 5 && gib < 7
}

/** Unknown adapters retain the existing UI until detection finishes. GTX
 * branding must never be treated as support for DLSS/Tensor Core features. */
export function supportsDlss(gpu: string | null | undefined): boolean {
  return !gpu || (/nvidia|geforce|rtx/i.test(gpu) && !/\bGTX\b/i.test(gpu))
}

/** Conservative starting point for a 6 GiB Turing laptop with 16 GiB RAM.
 * 30 is a cap, not a measured performance claim. FSR runtime is required. */
export function gtx16Preset(): { launch: Partial<LaunchOptions>; settings: Values } {
  return {
    launch: {
      console: 'series-s',
      resolution: '1280x720',
      cardBudget: 4608,
      streamBudget: 2048,
      keptMipsMb: 128,
      subrenderWorkers: 6,
      lazyPipelines: false,
      useMfgUnlocker: false,
      dlssInt8: 'off',
      ultrawide: false,
    },
    settings: {
      upscaler: 'fsr',
      upscaler_mode: 'quality',
      frame_rate: '30',
      frame_generation: 'off',
      frame_generator: 'fsr',
      ray_reconstruction: 'off',
      reflex: 'off',
      texture_detail: '2 levels down',
    },
  }
}
