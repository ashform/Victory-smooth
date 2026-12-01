//! Series X SDR profiles for the title's PC FidelityFX dispatch.
use anyhow::{Context, Result, ensure};
use victory_loader::PreparedImage;

const RETAIL_BUILD: &str = "b99f876b74d4a77f03af5f878223b27bd647b5c35a79d5decd9f716504239e93";
const SDR_MODE: u32 = 0x0615_c100;
const STOCK_SDR_MODE: [u8; 16] = [0, 15, 0, 0, 112, 8, 0, 0, 60, 0, 0, 0, 1, 0, 0, 0];

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(super) enum FsrPreset {
    Quality,
    Balanced,
    Performance,
}

impl FsrPreset {
    pub(super) fn requested() -> Result<Option<Self>> {
        match std::env::var("VICTORY_FSR_4K") {
            Err(std::env::VarError::NotPresent) => Ok(None),
            Ok(name) if name == "0" => Ok(None),
            Ok(name) => Self::from_name(&name.trim().to_ascii_lowercase())
                .map(Some)
                .with_context(|| {
                    format!("VICTORY_FSR_4K={name}: expected quality, balanced, performance or 0")
                }),
            Err(error) => Err(error.into()),
        }
    }

    pub(super) fn from_name(name: &str) -> Option<Self> {
        match name {
            "quality" => Some(Self::Quality),
            "balanced" => Some(Self::Balanced),
            "performance" => Some(Self::Performance),
            _ => None,
        }
    }

    pub(super) fn name(self) -> &'static str {
        match self {
            Self::Quality => "quality",
            Self::Balanced => "balanced",
            Self::Performance => "performance",
        }
    }

    // AMD SDK FFX_UPSCALE_QUALITY_MODE values and ratios.
    pub(super) fn mode(self) -> u8 {
        match self {
            Self::Quality => 1,
            Self::Balanced => 2,
            Self::Performance => 3,
        }
    }

    pub(super) fn render_scale(self) -> f32 {
        match self {
            Self::Quality => 2.0 / 3.0,
            Self::Balanced => 1.0 / 1.7,
            Self::Performance => 0.5,
        }
    }

    fn render_size(self, output: [u32; 2]) -> [u32; 2] {
        output.map(|size| (size as f32 * self.render_scale()) as u32)
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(super) struct FsrProfile {
    preset: FsrPreset,
    output: [u32; 2],
}

impl FsrProfile {
    /// Resource sizes and the title's FSR context are prepared at startup.
    /// Menu choices therefore apply to the next launch, using its own data dir.
    pub(super) fn with_menu(mut self, data: &std::path::Path) -> Self {
        use victory_core::fsr_menu;
        if std::env::var("VICTORY_FSR_MENU").as_deref() == Ok("0") {
            return self;
        }
        let path = fsr_menu::preference_path(data, self.output);
        match fsr_menu::read_preference(&path, self.output) {
            Ok(Some(mode)) => {
                // The menu and this profile accept the same three SDK modes.
                if let Some(preset) = FsrPreset::from_name(mode.name()) {
                    self.preset = preset;
                }
            }
            Ok(None) => {}
            Err(error) => eprintln!(
                "VIctory: ignoring FSR preference {}: {error}",
                path.display()
            ),
        }
        // SAFETY: startup only, before any title thread or GPU initialization.
        unsafe {
            std::env::set_var("VICTORY_FSR_4K", self.preset.name());
            std::env::set_var(
                "VICTORY_RENDER_SCALE",
                self.preset.render_scale().to_string(),
            );
        }
        let mode = match self.preset {
            FsrPreset::Quality => fsr_menu::Mode::Quality,
            FsrPreset::Balanced => fsr_menu::Mode::Balanced,
            FsrPreset::Performance => fsr_menu::Mode::Performance,
        };
        fsr_menu::configure(path.clone(), self.output, mode);
        println!(
            "FSR menu       F3, active {}, output {}, preferences {}",
            mode.name(),
            self.output_mode(),
            path.display()
        );
        self
    }

    fn from_output(preset: FsrPreset, output: Option<&str>) -> Result<Self> {
        let output = match output.unwrap_or("3840x2160") {
            "3840x2160" => [3840, 2160],
            "2560x1440" => [2560, 1440],
            "1920x1080" => [1920, 1080],
            other => anyhow::bail!("VICTORY_FSR_OUTPUT={other}: expected 1920x1080, 2560x1440 or 3840x2160"),
        };
        ensure!(output != [1920, 1080] || preset == FsrPreset::Quality, "1080p FSR currently supports Quality");
        Ok(Self { preset, output })
    }

    pub(super) fn requested() -> Result<Option<Self>> {
        let Some(preset) = FsrPreset::requested()? else {
            return Ok(None);
        };
        let output = std::env::var("VICTORY_FSR_OUTPUT").ok();
        let profile = Self::from_output(preset, output.as_deref())?;
        if profile.output != [3840, 2160] {
            ensure!(
                std::env::var("VICTORY_UI_PLANE").as_deref() == Ok("1")
                    && std::env::var("VICTORY_PLANES").as_deref() != Ok("0"),
                "FSR below 4K requires VICTORY_UI_PLANE=1 and the plane compositor"
            );
            ensure!(
                std::env::var("VICTORY_OUTPUT").as_deref() == Ok(profile.output_mode()),
                "FSR requires VICTORY_OUTPUT={} to match presentation", profile.output_mode()
            );
        }
        Ok(Some(profile))
    }

    pub(super) fn output_mode(self) -> &'static str {
        match self.output {
            [1920, 1080] => "1920x1080",
            [2560, 1440] => "2560x1440",
            _ => "3840x2160",
        }
    }

    pub(super) fn cache_subdir(self) -> String {
        if self.output == [1920, 1080] {
            format!("images/fsr-{}-1080p-ui-sdr", self.preset.name())
        } else if self.output == [2560, 1440] {
            format!("images/fsr-{}-1440p-ui-sdr", self.preset.name())
        } else {
            format!("images/fsr-{}-4k-sdr", self.preset.name())
        }
    }
}

pub(super) fn prepare_fsr(image: &mut PreparedImage, profile: FsrProfile) -> Result<()> {
    let FsrProfile { preset, output } = profile;
    ensure!(
        image.original_hash.to_hex().as_str() == RETAIL_BUILD,
        "FSR is unavailable for this retail game build"
    );
    ensure!(
        *field::<16>(image, SDR_MODE)? == STOCK_SDR_MODE,
        "Unexpected Series X SDR mode"
    );
    ensure!(
        *field::<4>(image, 0x0615_d95c)? == (2.0f32 / 3.0).to_le_bytes(),
        "Unexpected Series X FSR scene scale"
    );
    ensure!(
        *field::<8>(image, 0x007e_9421)? == [0xb8, 6, 0, 0, 0, 0x0f, 0x45, 0xc1],
        "Unexpected Series X temporal renderer selection"
    );
    ensure!(
        *field::<14>(image, 0x028e_f69a)?
            == [
                0x0f, 0xb6, 0xc0, 0x41, 0x89, 0x86, 0x90, 0, 0, 0, 0x84, 0xc0, 0x75, 0x0a
            ],
        "Unexpected Series X FSR render size selection"
    );
    const NATIVE_LOAD: u32 = 0x028e_f6a8;
    const QUALITY_LOAD: u32 = 0x028e_f6b2;
    ensure!(
        *field::<10>(image, NATIVE_LOAD)?
            == [0xc5, 0xfa, 0x10, 0x05, 0x28, 0x78, 0x6d, 0x03, 0xeb, 0x08]
            && *field::<8>(image, QUALITY_LOAD)?
                == [0xc5, 0xfa, 0x10, 0x05, 0xa2, 0xe2, 0x86, 0x03],
        "Unexpected Series X FSR scale instructions"
    );
    if output != [3840, 2160] {
        // Apply the supported scene size / 4K HUD layout before mapping.
        // Its settings feed the title's FSR context, resources and dispatch.
        victory_loader::resolution::prepare_separate_ui(image, (output[0], output[1]))?;
    }
    // The original selector has already run its capability check. An
    // explicit FSR session uses renderer 7 every time it queries this.
    *field::<8>(image, 0x007e_9421)? = [0xb8, 7, 0, 0, 0, 0x90, 0x90, 0x90];
    // Record the SDK mode and jump to the scaled-scene branch.
    *field::<14>(image, 0x028e_f69a)? = [
        0xb8,
        preset.mode(),
        0,
        0,
        0,
        0x41,
        0x89,
        0x86,
        0x90,
        0,
        0,
        0,
        0xeb,
        0x0a,
    ];
    if preset != FsrPreset::Quality {
        // The jump makes the native-scale instruction unreachable. Reuse
        // its RIP operand bytes for a private literal, leaving the constants
        // used by other passes unchanged.
        let local_scale = NATIVE_LOAD + 4;
        *field::<4>(image, local_scale)? = preset.render_scale().to_le_bytes();
        let displacement = local_scale as i32 - (QUALITY_LOAD as i32 + 8);
        *field::<4>(image, QUALITY_LOAD + 4)? = displacement.to_le_bytes();
    }
    tracing::info!(
        renderer = 7,
        preset = preset.name(),
        quality = preset.mode(),
        expected_render = ?preset.render_size(output),
        output = ?output,
        interface = ?[3840, 2160],
        "Selected Series X FSR display profile"
    );
    Ok(())
}

fn field<const N: usize>(image: &mut PreparedImage, rva: u32) -> Result<&mut [u8; N]> {
    let offset = image
        .info
        .rva_to_file_offset(rva)
        .context("Display profile field missing")? as usize;
    image
        .bytes
        .get_mut(offset..offset + N)
        .context("Incomplete display profile field")?
        .try_into()
        .context("Invalid display profile field length")
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn fsr_presets_leave_the_stock_scanout_and_settings_viewport() {
        let Some(path) = std::env::var_os("VICTORY_DISPLAY_PROFILE_TEST_IMAGE") else {
            return;
        };
        let bytes = std::fs::read(path).unwrap();
        for (preset, size) in [
            (FsrPreset::Quality, [2560, 1440]),
            (FsrPreset::Balanced, [2258, 1270]),
            (FsrPreset::Performance, [1920, 1080]),
        ] {
            let mut image = victory_loader::prepare(&bytes).unwrap();
            let scanout = *field::<5>(&mut image, 0x0247_ad4a).unwrap();
            let settings = *field::<8>(&mut image, 0x0580_48d4).unwrap();
            let profile = FsrProfile::from_output(preset, None).unwrap();
            prepare_fsr(&mut image, profile).unwrap();
            assert_eq!(*field::<16>(&mut image, SDR_MODE).unwrap(), STOCK_SDR_MODE);
            assert_eq!(*field::<5>(&mut image, 0x0247_ad4a).unwrap(), scanout);
            assert_eq!(*field::<8>(&mut image, 0x0580_48d4).unwrap(), settings);
            assert_eq!(
                *field::<4>(&mut image, 0x007e_9422).unwrap(),
                7u32.to_le_bytes()
            );
            assert_eq!(
                *field::<4>(&mut image, 0x028e_f69b).unwrap(),
                u32::from(preset.mode()).to_le_bytes()
            );
            assert_eq!(preset.render_size(profile.output), size);
            let disp = i32::from_le_bytes(*field::<4>(&mut image, 0x028e_f6b6).unwrap());
            let reference = 0x028e_f6ba_u32.wrapping_add_signed(disp);
            let scale = f32::from_le_bytes(*field::<4>(&mut image, reference).unwrap());
            assert_eq!([3840.0, 2160.0].map(|w| (w * scale) as u32), size);
        }
    }

    #[test]
    fn output_profiles_are_explicit_and_do_not_share_image_caches() {
        let old = FsrProfile::from_output(FsrPreset::Quality, None).unwrap();
        let qhd = FsrProfile::from_output(FsrPreset::Quality, Some("2560x1440")).unwrap();
        assert_eq!(old.output, [3840, 2160]);
        assert_eq!(qhd.preset.render_size(qhd.output), [1706, 960]);
        assert_ne!(old.cache_subdir(), qhd.cache_subdir());
        assert!(FsrProfile::from_output(FsrPreset::Quality, Some("1280x720")).is_err());
        let fhd = FsrProfile::from_output(FsrPreset::Quality, Some("1920x1080")).unwrap();
        assert_eq!(fhd.preset.render_size(fhd.output), [1280, 720]);
        assert_eq!(fhd.output_mode(), "1920x1080");
        assert_eq!(fhd.cache_subdir(), "images/fsr-quality-1080p-ui-sdr");
        assert_ne!(fhd.cache_subdir(), qhd.cache_subdir());
        assert_ne!(fhd.cache_subdir(), old.cache_subdir());
        assert!(FsrProfile::from_output(FsrPreset::Balanced, Some("1920x1080")).is_err());
        assert!(FsrProfile::from_output(FsrPreset::Performance, Some("1920x1080")).is_err());
        let perf = FsrProfile::from_output(FsrPreset::Performance, Some("2560x1440")).unwrap();
        assert_eq!(perf.preset.render_size(perf.output), [1280, 720]);
        assert_ne!(perf.cache_subdir(), qhd.cache_subdir());
        let balanced = FsrProfile::from_output(FsrPreset::Balanced, Some("2560x1440")).unwrap();
        assert_eq!(balanced.preset.mode(), 2);
        assert_eq!(balanced.preset.render_size(balanced.output), [1505, 847]);
        assert_ne!(balanced.cache_subdir(), qhd.cache_subdir());
        assert_ne!(balanced.cache_subdir(), perf.cache_subdir());
    }

    #[test]
    fn qhd_profiles_keep_the_interface_mode_and_original_display_calls() {
        let Some(path) = std::env::var_os("VICTORY_DISPLAY_PROFILE_TEST_IMAGE") else {
            return;
        };
        let bytes = std::fs::read(path).unwrap();
        for preset in [FsrPreset::Quality, FsrPreset::Balanced, FsrPreset::Performance] {
            let mut image = victory_loader::prepare(&bytes).unwrap();
            let output = victory_loader::resolution::OUTPUT;
            let original_tail = field::<61>(&mut image, output.at as u32).unwrap()[35..].to_vec();
            let profile = FsrProfile::from_output(preset, Some("2560x1440")).unwrap();
            prepare_fsr(&mut image, profile).unwrap();
            assert_eq!(*field::<16>(&mut image, SDR_MODE).unwrap(), STOCK_SDR_MODE);
            assert_eq!(
                u32::from_le_bytes(*field::<4>(&mut image, 0x247ad4b).unwrap()),
                94 << 20
            );
            let code = *field::<61>(&mut image, output.at as u32).unwrap();
            assert_eq!(&code[35..], original_tail);
            for (end, expected) in [(14, 0x615c0f0), (25, 0x615c100)] {
                let disp = i32::from_le_bytes(code[end - 4..end].try_into().unwrap());
                assert_eq!((output.at + end) as i64 + i64::from(disp), expected);
            }
            assert_eq!(code[29..32], [0xc6, 0x01, 0x01]); // enable the separate HUD
            assert_eq!(
                *field::<4>(&mut image, 0x007e_9422).unwrap(),
                7u32.to_le_bytes()
            );
            assert_eq!(
                *field::<4>(&mut image, 0x028e_f69b).unwrap(),
                u32::from(preset.mode()).to_le_bytes()
            );
            let disp = i32::from_le_bytes(*field::<4>(&mut image, 0x028e_f6b6).unwrap());
            let reference = 0x028e_f6ba_u32.wrapping_add_signed(disp);
            let scale = f32::from_le_bytes(*field::<4>(&mut image, reference).unwrap());
            assert_eq!(
                profile.output.map(|size| (size as f32 * scale) as u32),
                preset.render_size(profile.output)
            );
        }
    }

    #[test]
    fn fhd_quality_keeps_the_4k_interface_and_original_display_calls() {
        let Some(path) = std::env::var_os("VICTORY_DISPLAY_PROFILE_TEST_IMAGE") else {
            return;
        };
        let bytes = std::fs::read(path).unwrap();
        let mut image = victory_loader::prepare(&bytes).unwrap();
        let output = victory_loader::resolution::OUTPUT;
        let original_tail = field::<61>(&mut image, output.at as u32).unwrap()[35..].to_vec();
        let profile = FsrProfile::from_output(FsrPreset::Quality, Some("1920x1080")).unwrap();
        prepare_fsr(&mut image, profile).unwrap();
        assert_eq!(*field::<16>(&mut image, SDR_MODE).unwrap(), STOCK_SDR_MODE);
        assert_eq!(u32::from_le_bytes(*field::<4>(&mut image, 0x247ad4b).unwrap()), 82 << 20);
        let code = *field::<61>(&mut image, output.at as u32).unwrap();
        assert_eq!(&code[9..13], &1920u32.to_le_bytes());
        assert_eq!(&code[13..17], &1080u32.to_le_bytes());
        assert_eq!(code[21..25], [0x48, 0x8d, 0x14, 0x00]); // double scene dimensions for the 4K HUD
        assert_eq!(code[29..32], [0xc6, 0x01, 0x01]);
        assert_eq!(&code[35..], original_tail);
        assert_eq!(*field::<4>(&mut image, 0x007e_9422).unwrap(), 7u32.to_le_bytes());
        assert_eq!(*field::<4>(&mut image, 0x028e_f69b).unwrap(), 1u32.to_le_bytes());
        let displacement = i32::from_le_bytes(*field::<4>(&mut image, 0x028e_f6b6).unwrap());
        let reference = 0x028e_f6ba_u32.wrapping_add_signed(displacement);
        let scale = f32::from_le_bytes(*field::<4>(&mut image, reference).unwrap());
        assert_eq!(profile.output.map(|size| (size as f32 * scale) as u32), [1280, 720]);
    }

    #[test]
    fn qhd_preflight_failure_does_not_partially_patch_display_or_fsr() {
        let Some(path) = std::env::var_os("VICTORY_DISPLAY_PROFILE_TEST_IMAGE") else {
            return;
        };
        let bytes = std::fs::read(path).unwrap();
        let profile = FsrProfile::from_output(FsrPreset::Quality, Some("2560x1440")).unwrap();
        for changed in [0x615c0f0, 0x028e_f6b2] {
            let mut image = victory_loader::prepare(&bytes).unwrap();
            field::<1>(&mut image, changed).unwrap()[0] ^= 1;
            let before = blake3::hash(&image.bytes);
            assert!(prepare_fsr(&mut image, profile).is_err());
            assert_eq!(blake3::hash(&image.bytes), before);
        }
    }
}
