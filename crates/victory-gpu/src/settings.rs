//! Focus-aware polling shared by the presenter and the input bridge.

pub use victory_core::fsr_menu::{captures_input, enabled};

#[cfg(windows)]
use std::sync::atomic::{AtomicBool, AtomicU8, Ordering};

#[cfg(windows)]
static WINDOW_MESSAGES: AtomicBool = AtomicBool::new(false);
#[cfg(windows)]
static MESSAGE_KEYS: AtomicU8 = AtomicU8::new(0);

/// Prefer ordered window events so a short F3 tap cannot fall between frames
/// or be counted twice by the present and input workers.
#[cfg(windows)]
pub fn use_window_messages() {
    WINDOW_MESSAGES.store(true, Ordering::Release);
}

#[cfg(windows)]
pub fn key_message(vk: usize, down: bool, repeated: bool) {
    use victory_core::fsr_menu as menu;
    if !enabled() || (down && repeated) {
        return;
    }
    let bit = match vk {
        0x72 => menu::F3,
        0x1b => menu::ESCAPE,
        0x25 | 0x26 => menu::PREVIOUS,
        0x27 | 0x28 => menu::NEXT,
        0x0d => menu::ENTER,
        _ => return,
    };
    if down {
        MESSAGE_KEYS.fetch_or(bit, Ordering::AcqRel);
    } else {
        MESSAGE_KEYS.fetch_and(!bit, Ordering::AcqRel);
    }
    poll();
}

#[cfg(windows)]
pub fn poll() {
    use victory_core::fsr_menu as menu;
    use windows_sys::Win32::UI::Input::KeyboardAndMouse::GetAsyncKeyState;
    use windows_sys::Win32::UI::WindowsAndMessaging::{
        GetForegroundWindow, GetWindowThreadProcessId,
    };

    if !menu::enabled() {
        return;
    }
    let mut process = 0;
    // SAFETY: plain state queries; room for the process identifier.
    unsafe { GetWindowThreadProcessId(GetForegroundWindow(), &mut process) };
    let focused = process == std::process::id();
    if WINDOW_MESSAGES.load(Ordering::Acquire) {
        if !focused {
            MESSAGE_KEYS.store(0, Ordering::Release);
        }
        menu::update_keys(focused, MESSAGE_KEYS.load(Ordering::Acquire));
        return;
    }
    let down = |vk| {
        // SAFETY: a plain key-state query. The high bit is the held state;
        // the unreliable per-process "pressed since" bit is never used.
        unsafe { GetAsyncKeyState(vk) < 0 }
    };
    let mut keys = if down(0x72) { menu::F3 } else { 0 };
    if menu::captures_input() {
        if down(0x1b) {
            keys |= menu::ESCAPE;
        }
        if down(0x26) || down(0x25) {
            keys |= menu::PREVIOUS;
        }
        if down(0x28) || down(0x27) {
            keys |= menu::NEXT;
        }
        if down(0x0d) {
            keys |= menu::ENTER;
        }
    }
    menu::update_keys(focused, keys);
}

#[cfg(not(windows))]
pub fn poll() {}
