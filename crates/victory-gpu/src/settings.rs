//! Focus-aware polling shared by the presenter and the input bridge.
//! The title may not pump window key messages during play; use held-state
//! queries as the existing diagnostics hotkey does.

pub use victory_core::fsr_menu::{captures_input, enabled};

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
