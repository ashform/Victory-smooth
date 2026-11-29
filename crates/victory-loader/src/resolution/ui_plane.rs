//! Keep the Series X scene at 1080p or 1440p, but lay out the interface at its
//! 3840x2160 design size on the title's second display plane. The existing
//! presenter scales that plane to the scene, including fixed-pixel menus.
//!
//! Adapted for 1080p from UwUCammie/VIctory-7900XTX e55673a0 (PR #295),
//! whose separate interface mode was tested at 720p. Opt-in with
//! `VICTORY_UI_PLANE=1`, `VICTORY_OUTPUT=1920x1080` or `2560x1440`, and the
//! plane compositor. The scene's render scale is independent of this patch.

use std::ffi::OsStr;

use super::{OUTPUT, Site};

pub(super) fn requested(
    output: (u32, u32),
    setting: Option<&OsStr>,
    planes: Option<&OsStr>,
) -> bool {
    matches!(output, (1920, 1080) | (2560, 1440))
        && setting == Some(OsStr::new("1"))
        && planes != Some(OsStr::new("0"))
}

// Two SDR buffers for each plane, plus at least 2 MiB of alignment room:
// 1080p + 4K needs 82 MiB (the title's Series S pool); 1440p + 4K needs 94.
const SINGLE_POOL: [u8; 4] = (64u32 << 20).to_le_bytes();
const POOL: Site = Site {
    at: 0x247ad4b,
    what: "separate interface plane display pool",
    bytes: &SINGLE_POOL,
};

// The title's read-only display-mode table, not scratch space. Both pairs
// are compared before the 1440p code can load them. RIP-relative loads fit
// the existing patch without moving its height check or either title call.
const MODE_1440: Site = Site {
    at: 0x615c0f0,
    what: "1440p display mode",
    bytes: &[0x00, 0x0a, 0, 0, 0xa0, 0x05, 0, 0],
};
const MODE_4K: Site = Site {
    at: 0x615c100,
    what: "4K interface display mode",
    bytes: &[0x00, 0x0f, 0, 0, 0x70, 0x08, 0, 0],
};

fn pool_code(output: (u32, u32)) -> Option<[u8; 4]> {
    let mib = match output {
        (1920, 1080) => 82u32,
        (2560, 1440) => 94,
        _ => return None,
    };
    Some((mib << 20).to_le_bytes())
}

fn output_code(output: (u32, u32)) -> Option<Vec<u8>> {
    // RSI holds the video settings. Write the two sizes and enable the
    // existing uiOverlay path before the title initializes its display.
    let mut prefix = vec![0x48, 0x8d, 0x8e]; // lea rcx, [rsi + uiOverlay]
    prefix.extend(0x1e8u32.to_le_bytes());
    match output {
        (1920, 1080) => {
            // Keep the previously tested 1080p instructions byte for byte.
            prefix.extend([0x48, 0xb8]); // mov rax, packed scene size
            prefix.extend(1920u32.to_le_bytes());
            prefix.extend(1080u32.to_le_bytes());
            prefix.extend([0x48, 0x89, 0x41, 0x1c]); // resolutionFullscreen = rax
            prefix.extend([0x48, 0x8d, 0x14, 0x00]); // lea rdx, [rax + rax]: 3840x2160
        }
        (2560, 1440) => {
            prefix.extend([0x48, 0x8b, 0x05]); // mov rax, [1440p display mode]
            prefix.extend(super::rel(MODE_1440.at, OUTPUT.at + prefix.len() + 4));
            prefix.extend([0x48, 0x89, 0x41, 0x1c]); // resolutionFullscreen = rax
            prefix.extend([0x48, 0x8b, 0x15]); // mov rdx, [4K display mode]
            prefix.extend(super::rel(MODE_4K.at, OUTPUT.at + prefix.len() + 4));
        }
        _ => return None,
    }
    prefix.extend([0x48, 0x89, 0x51, 0x04]); // uiResolution = rdx
    prefix.extend([0xc6, 0x01, 0x01]); // uiOverlay = true
    prefix.extend([0x8b, 0x79, 0x20]); // edi = scene height; eax is its width
    // Keep the original height comparison, screen setter and renderer
    // notification, including the old height load, at their original addresses.
    let mut code = OUTPUT.bytes.to_vec();
    code[..prefix.len()].copy_from_slice(&prefix);
    Some(code)
}

/// The same display patch for an image prepared before mapping. Read-only
/// mode entries are included unchanged so all dependencies are checked first.
pub(super) fn image_sites(output: (u32, u32)) -> Option<Vec<(&'static Site, Vec<u8>)>> {
    let code = output_code(output)?;
    let pool = pool_code(output)?;
    let mut sites = Vec::new();
    if output == (2560, 1440) {
        sites.push((&MODE_1440, MODE_1440.bytes.to_vec()));
        sites.push((&MODE_4K, MODE_4K.bytes.to_vec()));
    }
    sites.extend([
        (&super::POOL_CHECK, super::pool_check_code()),
        (&POOL, pool.to_vec()),
        (&OUTPUT, code),
    ]);
    Some(sites)
}

#[cfg(windows)]
pub(super) unsafe fn apply(base: usize, size: usize, scene: (u32, u32)) -> super::Patched {
    let (Some(output), Some(pool)) = (output_code(scene), pool_code(scene)) else {
        return super::Patched::Failed("unsupported separate interface scene size");
    };
    if scene == (2560, 1440) {
        for mode in [&MODE_1440, &MODE_4K] {
            // SAFETY: the caller's mapped image; checked before any writes.
            let found = unsafe { super::matches(base, size, mode) };
            if found != super::Patched::Done {
                return found;
            }
        }
    }
    let pool_check = super::pool_check_code();
    // The output, larger pool, and unused-pool check are one dependent change.
    // SAFETY: the caller supplies a mapped image before title execution.
    unsafe {
        super::write_group(
            base,
            size,
            &[
                (&super::POOL_CHECK, &pool_check),
                (&POOL, &pool),
                (&OUTPUT, &output),
            ],
        )
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn requires_an_explicit_supported_override_and_the_compositor() {
        let on = Some(OsStr::new("1"));
        let off = Some(OsStr::new("0"));
        for output in [(1920, 1080), (2560, 1440)] {
            assert!(requested(output, on, None));
            assert!(requested(output, on, on));
            assert!(!requested(output, on, off));
            assert!(!requested(output, None, on));
            assert!(!requested(output, off, on));
        }
        for output in [(1280, 720), (1664, 936), (3840, 2160), (0, 0)] {
            assert!(!requested(output, on, on));
            assert!(output_code(output).is_none());
            assert!(pool_code(output).is_none());
        }
    }

    #[test]
    fn separates_interface_size_without_moving_the_titles_control_flow() {
        let code = output_code((1920, 1080)).unwrap();
        let scene = u64::from_le_bytes(code[9..17].try_into().unwrap());
        let unpack = |s: u64| (s as u32, (s >> 32) as u32);
        assert_eq!(unpack(scene), (1920, 1080));
        assert_eq!(unpack(2 * scene), (3840, 2160));
        assert_eq!(
            &code[21..25],
            &[0x48, 0x8d, 0x14, 0x00],
            "double the packed size"
        );
        assert_eq!(code.len(), OUTPUT.bytes.len());
        assert_eq!(
            code[35..],
            OUTPUT.bytes[35..],
            "keep the height load and both original calls"
        );
        let pairs_bytes = 2 * (1920u32 * 1080 + 3840 * 2160) * 4;
        assert_eq!(POOL.bytes, &SINGLE_POOL);
        assert!(pairs_bytes + (2 << 20) <= u32::from_le_bytes(pool_code((1920, 1080)).unwrap()));
        assert!(pairs_bytes > u32::from_le_bytes(SINGLE_POOL));
    }

    #[test]
    fn keeps_the_4k_interface_at_1440p_and_reserves_room_for_both_planes() {
        let code = output_code((2560, 1440)).unwrap();
        let target = |next: usize| {
            let offset = i32::from_le_bytes(code[next - 4..next].try_into().unwrap());
            (OUTPUT.at as i64 + next as i64 + i64::from(offset)) as usize
        };
        assert_eq!(&code[7..10], &[0x48, 0x8b, 0x05]);
        assert_eq!(target(14), MODE_1440.at);
        assert_eq!(&code[18..21], &[0x48, 0x8b, 0x15]);
        assert_eq!(target(25), MODE_4K.at);
        let unpack = |bytes: &[u8]| {
            (
                u32::from_le_bytes(bytes[..4].try_into().unwrap()),
                u32::from_le_bytes(bytes[4..].try_into().unwrap()),
            )
        };
        assert_eq!(unpack(MODE_1440.bytes), (2560, 1440));
        assert_eq!(unpack(MODE_4K.bytes), (3840, 2160));
        assert_eq!(code.len(), OUTPUT.bytes.len());
        assert_eq!(&code[25..35], &output_code((1920, 1080)).unwrap()[25..35]);
        assert_eq!(&code[35..], &OUTPUT.bytes[35..]);
        let pairs_bytes = 2 * (2560u32 * 1440 + 3840 * 2160) * 4;
        let pool = u32::from_le_bytes(pool_code((2560, 1440)).unwrap());
        assert_eq!(pool, 94 << 20);
        assert!(pairs_bytes + (2 << 20) <= pool);
        assert!(pairs_bytes + (2 << 20) > u32::from_le_bytes(pool_code((1920, 1080)).unwrap()));
    }

    #[cfg(windows)]
    #[test]
    fn rejects_changed_display_modes_before_touching_the_patch_sites() {
        use windows_sys::Win32::System::Memory::{
            MEM_COMMIT, MEM_RELEASE, MEM_RESERVE, PAGE_NOACCESS, PAGE_READONLY, PAGE_READWRITE,
            VirtualAlloc, VirtualFree, VirtualProtect,
        };
        // SAFETY: reserve a private image-shaped range, commit only the three
        // pages inspected by this patch, and never execute the patched image.
        unsafe {
            let size = MODE_4K.at + MODE_4K.bytes.len();
            let memory =
                VirtualAlloc(std::ptr::null(), size, MEM_RESERVE, PAGE_NOACCESS) as *mut u8;
            assert!(!memory.is_null());
            for at in [OUTPUT.at, POOL.at, MODE_1440.at] {
                assert!(
                    !VirtualAlloc(
                        memory.add(at & !0xfff).cast(),
                        0x1000,
                        MEM_COMMIT,
                        PAGE_READWRITE
                    )
                    .is_null()
                );
            }
            let sites = [&OUTPUT, &POOL, &super::super::POOL_CHECK];
            for site in sites.into_iter().chain([&MODE_1440, &MODE_4K]) {
                std::ptr::copy_nonoverlapping(
                    site.bytes.as_ptr(),
                    memory.add(site.at),
                    site.bytes.len(),
                );
            }
            for mode in [&MODE_1440, &MODE_4K] {
                memory.add(mode.at).write(mode.bytes[0] ^ 1);
                assert_eq!(
                    apply(memory as usize, size, (2560, 1440)),
                    super::super::Patched::Differs
                );
                for site in sites {
                    assert_eq!(
                        std::slice::from_raw_parts(memory.add(site.at), site.bytes.len()),
                        site.bytes
                    );
                }
                memory.add(mode.at).write(mode.bytes[0]);
            }
            let mut old = 0;
            assert_ne!(
                VirtualProtect(
                    memory.add(MODE_1440.at & !0xfff).cast(),
                    0x1000,
                    PAGE_READONLY,
                    &mut old
                ),
                0
            );
            assert_eq!(
                apply(memory as usize, size, (2560, 1440)),
                super::super::Patched::Done
            );
            assert_eq!(
                std::slice::from_raw_parts(memory.add(POOL.at), 4),
                pool_code((2560, 1440)).unwrap()
            );
            assert_eq!(
                std::slice::from_raw_parts(memory.add(OUTPUT.at), OUTPUT.bytes.len()),
                output_code((2560, 1440)).unwrap()
            );
            for mode in [&MODE_1440, &MODE_4K] {
                assert_eq!(
                    std::slice::from_raw_parts(memory.add(mode.at), mode.bytes.len()),
                    mode.bytes
                );
            }
            VirtualFree(memory.cast(), 0, MEM_RELEASE);
        }
    }

    #[cfg(windows)]
    #[test]
    fn native_code_writes_both_sizes_and_notifies_only_on_a_height_change() {
        use windows_sys::Win32::System::Diagnostics::Debug::FlushInstructionCache;
        use windows_sys::Win32::System::Memory::{
            MEM_COMMIT, MEM_RELEASE, MEM_RESERVE, PAGE_EXECUTE_READ, PAGE_READWRITE, VirtualAlloc,
            VirtualFree, VirtualProtect,
        };
        use windows_sys::Win32::System::Threading::GetCurrentProcess;

        // Replace the two title calls with small local stubs that record their
        // arguments. Execute the emitted code with the Windows x64 calling
        // convention, retaining its real conditional branches and register use.
        fn rip(code: &mut [u8], next: usize, target: usize) {
            let relative = (target as i32 - next as i32).to_le_bytes();
            code[next - 4..next].copy_from_slice(&relative);
        }
        const BODY: usize = 10;
        const SETTER: usize = 0x100;
        const NOTIFY: usize = 0x140;
        const DATA: usize = 0x1000;
        // SAFETY: private memory holds our code and writable counters. All
        // indirect calls finish before it is freed; no title code is executed.
        for scene in [(1920u32, 1080u32), (2560, 1440)] {
            unsafe {
                let memory = VirtualAlloc(
                    std::ptr::null(),
                    0x2000,
                    MEM_RESERVE | MEM_COMMIT,
                    PAGE_READWRITE,
                ) as *mut u8;
                assert!(!memory.is_null());
                let mut code = vec![0; 0x1000];
                // Save nonvolatile RSI/RDI/RBP, set RSI to the settings argument,
                // and provide aligned shadow space for the original two calls.
                code[..BODY]
                    .copy_from_slice(&[0x56, 0x57, 0x55, 0x48, 0x89, 0xce, 0x48, 0x83, 0xec, 0x20]);
                let body = output_code(scene).unwrap();
                code[BODY..BODY + body.len()].copy_from_slice(&body);
                if scene == (2560, 1440) {
                    rip(&mut code, BODY + 14, DATA + 0x40);
                    rip(&mut code, BODY + 25, DATA + 0x48);
                }
                rip(&mut code, BODY + 41, DATA); // previous screen height
                rip(&mut code, BODY + 50, SETTER);
                rip(&mut code, BODY + 61, NOTIFY);
                code[BODY + 61..BODY + 69]
                    .copy_from_slice(&[0x48, 0x83, 0xc4, 0x20, 0x5d, 0x5f, 0x5e, 0xc3]);
                // Capture ECX/EDX (width/height), increment the setter's count.
                let setter = [
                    0x89, 0x0d, 0, 0, 0, 0, 0x89, 0x15, 0, 0, 0, 0, 0xff, 0x05, 0, 0, 0, 0, 0xc3,
                ];
                code[SETTER..SETTER + setter.len()].copy_from_slice(&setter);
                rip(&mut code, SETTER + 6, DATA + 4);
                rip(&mut code, SETTER + 12, DATA + 8);
                rip(&mut code, SETTER + 18, DATA + 12);
                // Capture CL (height-change flag), increment the notify count.
                let notify = [0x88, 0x0d, 0, 0, 0, 0, 0xff, 0x05, 0, 0, 0, 0, 0xc3];
                code[NOTIFY..NOTIFY + notify.len()].copy_from_slice(&notify);
                rip(&mut code, NOTIFY + 6, DATA + 16);
                rip(&mut code, NOTIFY + 12, DATA + 20);
                std::ptr::copy_nonoverlapping(code.as_ptr(), memory, code.len());
                std::ptr::copy_nonoverlapping(MODE_1440.bytes.as_ptr(), memory.add(DATA + 0x40), 8);
                std::ptr::copy_nonoverlapping(MODE_4K.bytes.as_ptr(), memory.add(DATA + 0x48), 8);
                let mut old = 0;
                assert_ne!(
                    VirtualProtect(memory.cast(), 0x1000, PAGE_EXECUTE_READ, &mut old),
                    0
                );
                assert_ne!(
                    FlushInstructionCache(GetCurrentProcess(), memory.cast(), code.len()),
                    0
                );
                let run: unsafe extern "system" fn(*mut u8) = std::mem::transmute(memory);
                for (height, notifications) in [(scene.1, 0u32), (2160, 1)] {
                    std::ptr::write_bytes(memory.add(DATA), 0, 24);
                    memory.add(DATA).cast::<u32>().write(height);
                    let mut video = [0xaa; 0x220];
                    run(video.as_mut_ptr());
                    let mut expected = [0xaa; 0x220];
                    expected[0x1e8] = 1;
                    for (at, value) in [
                        (0x1ec, 3840u32),
                        (0x1f0, 2160),
                        (0x204, scene.0),
                        (0x208, scene.1),
                    ] {
                        expected[at..at + 4].copy_from_slice(&value.to_le_bytes());
                    }
                    assert_eq!(
                        video, expected,
                        "only the output and interface settings change"
                    );
                    let read = |at| memory.add(DATA + at).cast::<u32>().read();
                    assert_eq!((read(4), read(8), read(12)), (scene.0, scene.1, 1));
                    assert_eq!(read(20), notifications);
                    assert_eq!(
                        read(16),
                        notifications,
                        "the notify flag is true when called"
                    );
                }
                VirtualFree(memory.cast(), 0, MEM_RELEASE);
            }
        }
    }
}
