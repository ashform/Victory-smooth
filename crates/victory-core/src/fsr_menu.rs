//! FSR preferences and the presentation menu's input state. A selection is
//! saved for the next process: the running title's resources stay unchanged.

use std::fs::{self, OpenOptions};
use std::io::{self, Read, Write};
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicBool, AtomicU64, Ordering};
use std::sync::{Mutex, OnceLock};

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Mode {
    Quality,
    Balanced,
    Performance,
}

impl Mode {
    pub const ALL: [Self; 3] = [Self::Quality, Self::Balanced, Self::Performance];

    pub fn from_name(name: &str) -> Option<Self> {
        match name {
            "quality" => Some(Self::Quality),
            "balanced" => Some(Self::Balanced),
            "performance" => Some(Self::Performance),
            _ => None,
        }
    }

    pub const fn name(self) -> &'static str {
        match self {
            Self::Quality => "quality",
            Self::Balanced => "balanced",
            Self::Performance => "performance",
        }
    }

    pub fn supported(self, output: [u32; 2]) -> bool {
        match output {
            [1920, 1080] => self == Self::Quality,
            [2560, 1440] | [3840, 2160] => true,
            _ => false,
        }
    }
}

pub fn preference_path(data: &Path, [width, height]: [u32; 2]) -> PathBuf {
    data.join(format!("victory-fsr-{width}x{height}.txt"))
}

/// Missing preferences use the launch preset. Bad or oversized files are
/// reported to the caller, which can keep that preset and warn the user.
pub fn read_preference(path: &Path, output: [u32; 2]) -> io::Result<Option<Mode>> {
    let file = match fs::File::open(path) {
        Ok(file) => file,
        Err(error) if error.kind() == io::ErrorKind::NotFound => return Ok(None),
        Err(error) => return Err(error),
    };
    let mut text = String::new();
    file.take(129).read_to_string(&mut text)?;
    let invalid = || io::Error::new(io::ErrorKind::InvalidData, "invalid FSR preference");
    if text.len() > 128 {
        return Err(invalid());
    }
    let mut words = text.split_whitespace();
    if words.next() != Some("v1")
        || words.next() != Some(format!("{}x{}", output[0], output[1]).as_str())
    {
        return Err(invalid());
    }
    let mode = words.next().and_then(Mode::from_name).ok_or_else(invalid)?;
    if words.next().is_some() || !mode.supported(output) {
        return Err(invalid());
    }
    Ok(Some(mode))
}

/// Replace only our preference file, after the complete new value is written.
/// The previous setting survives a failed write. Temp files live beside it.
pub fn write_preference(path: &Path, output: [u32; 2], mode: Mode) -> io::Result<()> {
    if !mode.supported(output) {
        return Err(io::Error::new(
            io::ErrorKind::InvalidInput,
            "unsupported FSR mode",
        ));
    }
    static SERIAL: AtomicU64 = AtomicU64::new(0);
    let name = path
        .file_name()
        .ok_or_else(|| io::Error::other("missing preference filename"))?;
    let mut temporary_name = name.to_os_string();
    temporary_name.push(format!(
        ".{}.{}.tmp",
        std::process::id(),
        SERIAL.fetch_add(1, Ordering::Relaxed)
    ));
    let temporary = path.with_file_name(temporary_name);
    let mut file = OpenOptions::new()
        .write(true)
        .create_new(true)
        .open(&temporary)?;
    let result = (|| {
        writeln!(file, "v1 {}x{} {}", output[0], output[1], mode.name())?;
        file.sync_all()?;
        drop(file);
        fs::rename(&temporary, path)
    })();
    if result.is_err() {
        let _ = fs::remove_file(temporary);
    }
    result
}

pub const F3: u8 = 1;
pub const ESCAPE: u8 = 2;
pub const PREVIOUS: u8 = 4;
pub const NEXT: u8 = 8;
pub const ENTER: u8 = 16;

#[derive(Clone, Debug, PartialEq, Eq)]
pub enum Status {
    Ready,
    Saved,
    SaveFailed,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Snapshot {
    pub output: [u32; 2],
    pub current: Mode,
    pub selected: Mode,
    pub saved: Mode,
    pub status: Status,
    pub revision: u64,
}

struct Menu {
    view: Snapshot,
    path: PathBuf,
    open: bool,
    captured: bool,
    previous_keys: u8,
}

impl Menu {
    fn new(path: PathBuf, output: [u32; 2], current: Mode) -> Self {
        Self {
            view: Snapshot {
                output,
                current,
                selected: current,
                saved: current,
                status: Status::Ready,
                revision: 0,
            },
            path,
            open: false,
            captured: false,
            previous_keys: 0,
        }
    }

    fn keys(&mut self, focused: bool, down: u8) {
        let pressed = down & !self.previous_keys;
        self.previous_keys = down;
        if !focused {
            self.open = false;
            self.captured = false;
            self.view.selected = self.view.saved;
            return;
        }
        if pressed & F3 != 0 || (self.open && pressed & ESCAPE != 0) {
            self.open = !self.open;
            self.view.selected = self.view.saved;
            self.view.status = Status::Ready;
            self.view.revision += 1;
            // Keep the closing key out of the title until it is released.
            self.captured = true;
            eprintln!(
                "VIctory: FSR menu {}",
                if self.open { "opened" } else { "closed" }
            );
        } else if self.open {
            if pressed & (PREVIOUS | NEXT) != 0 {
                let index = Mode::ALL
                    .iter()
                    .position(|&mode| mode == self.view.selected)
                    .unwrap_or(0);
                let step = if pressed & PREVIOUS != 0 { 2 } else { 1 };
                for count in 1..=3 {
                    let next = Mode::ALL[(index + step * count) % 3];
                    if next.supported(self.view.output) {
                        self.view.selected = next;
                        break;
                    }
                }
                self.view.status = Status::Ready;
                self.view.revision += 1;
            }
            if pressed & ENTER != 0 {
                match write_preference(&self.path, self.view.output, self.view.selected) {
                    Ok(()) => {
                        self.view.saved = self.view.selected;
                        self.view.status = Status::Saved;
                        eprintln!(
                            "VIctory: FSR {} saved for next launch ({})",
                            self.view.saved.name(),
                            self.path.display()
                        );
                    }
                    Err(error) => {
                        self.view.status = Status::SaveFailed;
                        eprintln!("VIctory: FSR preference was not saved: {error}");
                    }
                }
                self.view.revision += 1;
            }
        }
        self.captured = self.open || (self.captured && down != 0);
    }
}

static MENU: OnceLock<Mutex<Menu>> = OnceLock::new();
static OPEN: AtomicBool = AtomicBool::new(false);
static CAPTURED: AtomicBool = AtomicBool::new(false);
static KEYS_HELD: AtomicBool = AtomicBool::new(false);

/// Called once, before title execution, with the effective startup preset.
pub fn configure(path: PathBuf, output: [u32; 2], current: Mode) {
    let _ = MENU.set(Mutex::new(Menu::new(path, output, current)));
}

pub fn enabled() -> bool {
    MENU.get().is_some()
}

pub fn captures_input() -> bool {
    CAPTURED.load(Ordering::Acquire)
}

pub fn update_keys(focused: bool, down: u8) {
    let Some(menu) = MENU.get() else { return };
    if !OPEN.load(Ordering::Acquire)
        && !captures_input()
        && !KEYS_HELD.load(Ordering::Acquire)
        && down == 0
    {
        return;
    }
    // A title thread may be temporarily suspended by the memory bridge.
    // Presentation/input publication must not wait for a lock it holds.
    // A held key is sampled again on the next poll.
    let Ok(mut menu) = menu.try_lock() else {
        return;
    };
    menu.keys(focused, down);
    OPEN.store(menu.open, Ordering::Release);
    CAPTURED.store(menu.captured, Ordering::Release);
    KEYS_HELD.store(down != 0, Ordering::Release);
}

pub fn snapshot() -> Option<Snapshot> {
    if !OPEN.load(Ordering::Acquire) {
        return None;
    }
    let menu = MENU.get()?.try_lock().ok()?;
    menu.open.then(|| menu.view.clone())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn render_and_input_skip_a_lock_held_by_another_thread() {
        let dir = tempfile::tempdir().unwrap();
        configure(
            preference_path(dir.path(), [2560, 1440]),
            [2560, 1440],
            Mode::Quality,
        );
        OPEN.store(true, Ordering::Release);
        CAPTURED.store(true, Ordering::Release);
        let held = MENU.get().unwrap().lock().unwrap();
        let (sender, receiver) = std::sync::mpsc::channel();
        let worker = std::thread::spawn(move || {
            update_keys(true, F3);
            sender.send(snapshot()).unwrap();
        });
        let response = receiver.recv_timeout(std::time::Duration::from_millis(500));
        drop(held);
        worker.join().unwrap();
        assert_eq!(response.unwrap(), None);
        OPEN.store(false, Ordering::Release);
        CAPTURED.store(false, Ordering::Release);
    }

    #[test]
    fn preferences_replace_and_validate_output_without_changing_game_data() {
        let dir = tempfile::tempdir().unwrap();
        let path = preference_path(dir.path(), [2560, 1440]);
        assert_eq!(read_preference(&path, [2560, 1440]).unwrap(), None);
        for mode in Mode::ALL {
            write_preference(&path, [2560, 1440], mode).unwrap();
            assert_eq!(read_preference(&path, [2560, 1440]).unwrap(), Some(mode));
        }
        assert!(read_preference(&path, [1920, 1080]).is_err());
        assert_eq!(fs::read_dir(dir.path()).unwrap().count(), 1);
        for invalid in [
            "v2 2560x1440 quality",
            "v1 2560x1440 native",
            "v1 2560x1440 quality extra",
        ] {
            fs::write(&path, invalid).unwrap();
            assert!(read_preference(&path, [2560, 1440]).is_err());
        }
        fs::write(&path, " ".repeat(129)).unwrap();
        assert!(read_preference(&path, [2560, 1440]).is_err());
    }

    #[test]
    fn navigation_save_and_close_never_change_current_mode() {
        let dir = tempfile::tempdir().unwrap();
        let path = preference_path(dir.path(), [2560, 1440]);
        let mut menu = Menu::new(path.clone(), [2560, 1440], Mode::Quality);
        for key in [F3, 0, NEXT, 0, ENTER, 0, ESCAPE] {
            menu.keys(true, key);
        }
        assert!(!menu.open);
        assert!(menu.captured);
        assert_eq!(menu.view.current, Mode::Quality);
        assert_eq!(
            read_preference(&path, [2560, 1440]).unwrap(),
            Some(Mode::Balanced)
        );
        menu.keys(true, ESCAPE); // repeat does not reopen or leak
        assert!(!menu.open);
        menu.keys(true, 0);
        assert!(!menu.captured);
        for key in [F3, 0, NEXT, 0, F3, 0, F3] {
            menu.keys(true, key);
        }
        assert_eq!(menu.view.selected, Mode::Balanced); // unsaved selection discarded
        menu.keys(false, 0);
        assert!(!menu.open && !menu.captured);
    }

    #[test]
    fn unsupported_modes_are_skipped_and_save_errors_do_not_claim_success() {
        let dir = tempfile::tempdir().unwrap();
        let mut menu = Menu::new(
            dir.path().join("missing/setting.txt"),
            [1920, 1080],
            Mode::Quality,
        );
        for key in [F3, 0, NEXT, 0, PREVIOUS, 0, ENTER] {
            menu.keys(true, key);
        }
        assert_eq!(menu.view.selected, Mode::Quality);
        assert_eq!(menu.view.status, Status::SaveFailed);
        assert_eq!(menu.view.saved, Mode::Quality);
        assert!(
            write_preference(
                &dir.path().join("setting.txt"),
                [1920, 1080],
                Mode::Balanced
            )
            .is_err()
        );
    }
}
