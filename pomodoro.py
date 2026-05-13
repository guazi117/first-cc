"""
番茄钟桌面应用 — Pomodoro Timer
A feature-rich Pomodoro technique timer built with tkinter.
"""

import tkinter as tk
from tkinter import ttk, font
import time
import math
import json
import os
from datetime import datetime

try:
    import winsound
    HAS_WINSOUND = True
except ImportError:
    HAS_WINSOUND = False

# ── Configuration ────────────────────────────────────────────────
CONFIG_FILE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "pomodoro_config.json")

DEFAULT_CONFIG = {
    "work_minutes": 25,
    "short_break_minutes": 5,
    "long_break_minutes": 15,
    "pomodoros_until_long_break": 4,
    "always_on_top": True,
    "sound_enabled": True,
    "opacity": 1.0,
}

# Colors — modern Pomodoro theme
COLORS = {
    "bg": "#2B2B2B",
    "fg": "#FFFFFF",
    "accent": "#E54B4B",
    "accent_dark": "#C0392B",
    "accent_light": "#FF6B6B",
    "green": "#27AE60",
    "blue": "#3498DB",
    "orange": "#F39C12",
    "gray": "#555555",
    "light_gray": "#808080",
    "card_bg": "#363636",
    "card_border": "#444444",
    "success": "#2ECC71",
    "warning": "#F1C40F",
}

FONTS = {
    "timer": ("Segoe UI", 56, "bold"),
    "label": ("Segoe UI", 14),
    "button": ("Segoe UI", 11, "bold"),
    "small": ("Segoe UI", 10),
    "counter": ("Segoe UI", 12),
    "title": ("Segoe UI", 16, "bold"),
}


class PomodoroTimer:
    """Main Pomodoro Timer application."""

    def __init__(self):
        self.config = self.load_config()
        self.root = tk.Tk()
        self.root.title("番茄钟")
        self.root.geometry("380x520")
        self.root.configure(bg=COLORS["bg"])
        self.root.resizable(False, False)

        # Window icon (create a simple colored square)
        self.set_window_icon()

        # State
        self.state = "idle"  # idle | running | paused
        self.mode = "work"   # work | short_break | long_break
        self.time_remaining = self.get_mode_seconds("work")
        self.pomodoro_count = 0
        self.session_count = 0
        self.timer_id = None
        self.animation_id = None

        # Always on top
        self.root.attributes("-topmost", self.config["always_on_top"])
        self.root.attributes("-alpha", self.config["opacity"])

        # Build UI
        self.setup_ui()
        self.update_display()

        # Bind window close
        self.root.protocol("WM_DELETE_WINDOW", self.on_close)

        # Keyboard shortcuts
        self.root.bind("<space>", lambda e: self.toggle_timer())
        self.root.bind("<Escape>", lambda e: self.reset_timer())
        self.root.bind("<Control-s>", lambda e: self.open_settings())

    def set_window_icon(self):
        """Create a simple application icon."""
        icon = tk.PhotoImage(width=32, height=32)
        icon.put(("#E54B4B",), to=(0, 0, 32, 32))
        self.root.iconphoto(True, icon)

    # ── Configuration ─────────────────────────────────────────────

    def load_config(self):
        """Load configuration from file or use defaults."""
        if os.path.exists(CONFIG_FILE):
            try:
                with open(CONFIG_FILE, "r", encoding="utf-8") as f:
                    cfg = json.load(f)
                    merged = DEFAULT_CONFIG.copy()
                    merged.update(cfg)
                    return merged
            except Exception:
                pass
        return DEFAULT_CONFIG.copy()

    def save_config(self):
        """Save configuration to file."""
        try:
            with open(CONFIG_FILE, "w", encoding="utf-8") as f:
                json.dump(self.config, f, indent=2, ensure_ascii=False)
        except Exception:
            pass

    # ── Timer Logic ──────────────────────────────────────────────

    def get_mode_seconds(self, mode):
        """Get total seconds for a given mode."""
        if mode == "work":
            return self.config["work_minutes"] * 60
        elif mode == "short_break":
            return self.config["short_break_minutes"] * 60
        else:
            return self.config["long_break_minutes"] * 60

    def format_time(self, seconds):
        """Format seconds to MM:SS string."""
        m, s = divmod(max(0, seconds), 60)
        return f"{m:02d}:{s:02d}"

    def toggle_timer(self):
        """Start or pause the timer."""
        if self.state == "idle":
            self.state = "running"
            self.start_btn.configure(text="暂停", fg="white", bg=COLORS["orange"])
            self.tick()
        elif self.state == "running":
            self.state = "paused"
            self.start_btn.configure(text="继续", fg="white", bg=COLORS["green"])
            if self.timer_id:
                self.root.after_cancel(self.timer_id)
                self.timer_id = None
        elif self.state == "paused":
            self.state = "running"
            self.start_btn.configure(text="暂停", fg="white", bg=COLORS["orange"])
            self.tick()

    def tick(self):
        """Main timer loop — called every second."""
        if self.state != "running":
            return

        self.time_remaining -= 1
        self.update_display()
        self.draw_progress()

        if self.time_remaining <= 0:
            self.timer_complete()
            return

        self.timer_id = self.root.after(1000, self.tick)

    def timer_complete(self):
        """Handle timer completion — play sound and switch mode."""
        self.state = "idle"
        self.start_btn.configure(text="开始", fg="white", bg=COLORS["accent"])

        # Play sound
        if self.config["sound_enabled"] and HAS_WINSOUND:
            self.play_notification_sound()

        # Flash window
        self.flash_window()

        if self.mode == "work":
            self.pomodoro_count += 1
            self.session_count += 1
            if self.pomodoro_count >= self.config["pomodoros_until_long_break"]:
                self.pomodoro_count = 0
                self.switch_mode("long_break", auto_start=False)
                self.show_notification("🎉 太棒了！", "开始长休息吧！")
            else:
                self.switch_mode("short_break", auto_start=False)
                self.show_notification("✅ 工作完成！", "休息一下吧！")
            self.update_dots()
        else:
            self.switch_mode("work", auto_start=False)
            self.show_notification("⏰ 休息结束", "开始下一个番茄！")

        self.update_display()

    def reset_timer(self):
        """Reset the current timer to its full duration."""
        self.stop_timer()
        self.time_remaining = self.get_mode_seconds(self.mode)
        self.state = "idle"
        self.start_btn.configure(text="开始", fg="white", bg=COLORS["accent"])
        self.update_display()
        self.draw_progress()

    def stop_timer(self):
        """Stop all timer-related callbacks."""
        self.state = "idle"
        if self.timer_id:
            self.root.after_cancel(self.timer_id)
            self.timer_id = None

    def switch_mode(self, mode, auto_start=True):
        """Switch between work/break modes."""
        self.stop_timer()
        self.mode = mode
        self.time_remaining = self.get_mode_seconds(mode)
        self.update_mode_indicator()
        self.update_display()
        self.draw_progress()

        if auto_start:
            self.toggle_timer()

    # ── Sound & Notifications ────────────────────────────────────

    def play_notification_sound(self):
        """Play a notification sound."""
        try:
            # Play a series of beeps
            for _ in range(3):
                winsound.Beep(880, 200)
                time.sleep(0.1)
            winsound.Beep(1047, 400)
        except Exception:
            pass

    def flash_window(self):
        """Briefly flash the window to get attention."""
        self.root.attributes("-alpha", 0.6)
        self.root.attributes("-alpha", 1.0)

    def show_notification(self, title, message):
        """Show a notification dialog."""
        top = tk.Toplevel(self.root)
        top.title("")
        top.geometry("300x150")
        top.configure(bg=COLORS["bg"])
        top.resizable(False, False)
        top.attributes("-topmost", True)
        top.transient(self.root)
        top.grab_set()

        # Center on parent
        x = self.root.winfo_x() + (self.root.winfo_width() - 300) // 2
        y = self.root.winfo_y() + (self.root.winfo_height() - 150) // 2
        top.geometry(f"+{x}+{y}")

        ttk.Separator(top, orient="horizontal").pack(fill="x", padx=20, pady=(0, 10))

        tk.Label(top, text=title, font=FONTS["title"],
                 bg=COLORS["bg"], fg=COLORS["accent"]).pack(pady=(20, 5))
        tk.Label(top, text=message, font=FONTS["label"],
                 bg=COLORS["bg"], fg=COLORS["fg"]).pack(pady=(0, 15))

        tk.Button(top, text="确定", command=top.destroy,
                  bg=COLORS["accent"], fg="white",
                  font=FONTS["button"], relief="flat",
                  padx=20, pady=5, bd=0,
                  activebackground=COLORS["accent_dark"],
                  activeforeground="white",
                  cursor="hand2").pack(pady=(5, 10))

        # Auto-close after 3 seconds
        top.after(3000, lambda: top.destroy() if top.winfo_exists() else None)

    # ── UI Setup ─────────────────────────────────────────────────

    def setup_ui(self):
        """Build the user interface."""
        # Main container
        main = tk.Frame(self.root, bg=COLORS["bg"])
        main.pack(fill="both", expand=True, padx=20, pady=20)

        # ── Header ──
        header = tk.Frame(main, bg=COLORS["bg"])
        header.pack(fill="x", pady=(0, 15))

        tk.Label(header, text="🍅 番茄钟", font=FONTS["title"],
                 bg=COLORS["bg"], fg=COLORS["fg"]).pack(side="left")

        # Settings button
        settings_btn = tk.Button(header, text="⚙", font=("Segoe UI", 16),
                                 bg=COLORS["bg"], fg=COLORS["light_gray"],
                                 relief="flat", bd=0, cursor="hand2",
                                 activebackground=COLORS["bg"],
                                 activeforeground=COLORS["fg"],
                                 command=self.open_settings)
        settings_btn.pack(side="right")

        # ── Mode Indicator ──
        self.mode_frame = tk.Frame(main, bg=COLORS["card_bg"],
                                    highlightbackground=COLORS["card_border"],
                                    highlightthickness=1)
        self.mode_frame.pack(fill="x", pady=(0, 20))

        self.mode_indicator = tk.Label(
            self.mode_frame,
            text="专注工作",
            font=FONTS["label"],
            bg=COLORS["card_bg"],
            fg=COLORS["accent"],
            pady=8,
        )
        self.mode_indicator.pack()

        # ── Timer Display (Canvas for circular progress) ──
        self.canvas_size = 280
        self.canvas = tk.Canvas(
            main,
            width=self.canvas_size,
            height=self.canvas_size,
            bg=COLORS["bg"],
            highlightthickness=0,
        )
        self.canvas.pack(pady=(0, 20))

        # Create progress circle
        self.center = self.canvas_size // 2
        self.radius = 115
        self.progress_bg = self.canvas.create_oval(
            self.center - self.radius,
            self.center - self.radius,
            self.center + self.radius,
            self.center + self.radius,
            outline=COLORS["gray"],
            width=8,
        )

        # Timer text
        self.timer_label = self.canvas.create_text(
            self.center, self.center - 20,
            text="25:00",
            font=FONTS["timer"],
            fill=COLORS["fg"],
            anchor="center",
        )

        # Status text below timer
        self.status_label = self.canvas.create_text(
            self.center, self.center + 35,
            text="点击「开始」启动计时",
            font=FONTS["small"],
            fill=COLORS["light_gray"],
            anchor="center",
        )

        # ── Session Counter ──
        counter_frame = tk.Frame(main, bg=COLORS["bg"])
        counter_frame.pack(fill="x", pady=(0, 15))

        self.counter_label = tk.Label(
            counter_frame,
            text="今日已完成: 0 个番茄",
            font=FONTS["counter"],
            bg=COLORS["bg"],
            fg=COLORS["light_gray"],
        )
        self.counter_label.pack()

        # ── Pomodoro Dots ──
        self.dots_frame = tk.Frame(main, bg=COLORS["bg"])
        self.dots_frame.pack(pady=(0, 15))
        self.pomodoro_dots = []
        for i in range(self.config["pomodoros_until_long_break"]):
            dot = tk.Canvas(self.dots_frame, width=14, height=14,
                            bg=COLORS["bg"], highlightthickness=0)
            dot.pack(side="left", padx=3)
            dot.create_oval(2, 2, 12, 12, outline=COLORS["gray"], width=2,
                            fill=COLORS["bg"])
            self.pomodoro_dots.append(dot)

        # ── Control Buttons ──
        controls = tk.Frame(main, bg=COLORS["bg"])
        controls.pack(fill="x")

        btn_frame = tk.Frame(controls, bg=COLORS["bg"])
        btn_frame.pack()

        self.start_btn = self.create_button(
            btn_frame, "开始", COLORS["accent"], self.toggle_timer, width=100
        )
        self.start_btn.pack(side="left", padx=5)

        self.reset_btn = self.create_button(
            btn_frame, "重置", COLORS["gray"], self.reset_timer, width=80
        )
        self.reset_btn.pack(side="left", padx=5)

        self.skip_btn = self.create_button(
            btn_frame, "跳过", COLORS["blue"], self.skip_phase, width=80
        )
        self.skip_btn.pack(side="left", padx=5)

    def create_button(self, parent, text, color, command, width=80):
        """Create a styled button."""
        btn = tk.Button(
            parent,
            text=text,
            font=FONTS["button"],
            bg=color,
            fg="white",
            relief="flat",
            bd=0,
            padx=10,
            pady=8,
            width=width // 10,
            cursor="hand2",
            activebackground=self.lighten_color(color),
            activeforeground="white",
            command=command,
        )
        return btn

    @staticmethod
    def lighten_color(color):
        """Lighten a hex color for hover effect."""
        try:
            r, g, b = int(color[1:3], 16), int(color[3:5], 16), int(color[5:7], 16)
            r = min(255, r + 30)
            g = min(255, g + 30)
            b = min(255, b + 30)
            return f"#{r:02x}{g:02x}{b:02x}"
        except Exception:
            return color

    # ── UI Updates ────────────────────────────────────────────────

    def update_display(self):
        """Update timer text and status."""
        self.canvas.itemconfig(
            self.timer_label,
            text=self.format_time(self.time_remaining),
        )

        if self.state == "running":
            self.canvas.itemconfig(
                self.status_label, text="⏳ 专注中...", fill=COLORS["accent"]
            )
        elif self.state == "paused":
            self.canvas.itemconfig(
                self.status_label, text="⏸ 已暂停", fill=COLORS["warning"]
            )
        elif self.state == "idle":
            if self.mode == "work":
                self.canvas.itemconfig(
                    self.status_label, text="准备开始", fill=COLORS["light_gray"]
                )
            else:
                self.canvas.itemconfig(
                    self.status_label, text="休息时间", fill=COLORS["green"]
                )

        # Update session counter
        self.counter_label.configure(
            text=f"今日已完成: {self.session_count} 个番茄"
        )

    def update_mode_indicator(self):
        """Update the mode label and color."""
        texts = {
            "work": ("专注工作", COLORS["accent"]),
            "short_break": ("短休息", COLORS["green"]),
            "long_break": ("长休息", COLORS["blue"]),
        }
        text, color = texts.get(self.mode, ("专注工作", COLORS["accent"]))
        self.mode_indicator.configure(text=text, fg=color)

        # Update skip button color to match mode
        skip_colors = {
            "work": COLORS["blue"],
            "short_break": COLORS["green"],
            "long_break": COLORS["blue"],
        }
        self.skip_btn.configure(bg=skip_colors.get(self.mode, COLORS["blue"]))

    def draw_progress(self):
        """Draw the circular progress indicator."""
        total = self.get_mode_seconds(self.mode)
        if total <= 0:
            return

        progress = self.time_remaining / total
        angle = 360 * (1 - progress)

        # Define colors per mode
        progress_colors = {
            "work": COLORS["accent"],
            "short_break": COLORS["green"],
            "long_break": COLORS["blue"],
        }
        color = progress_colors.get(self.mode, COLORS["accent"])

        # Draw arc
        self.canvas.delete("progress_arc")
        if angle > 0:
            self.canvas.create_arc(
                self.center - self.radius,
                self.center - self.radius,
                self.center + self.radius,
                self.center + self.radius,
                start=90,
                extent=-angle,
                outline=color,
                width=8,
                style="arc",
                tag="progress_arc",
            )

    def skip_phase(self):
        """Skip the current phase."""
        self.timer_complete()

    # ── Settings Dialog ──────────────────────────────────────────

    def open_settings(self):
        """Open the settings dialog."""
        dialog = tk.Toplevel(self.root)
        dialog.title("设置")
        dialog.geometry("320x380")
        dialog.configure(bg=COLORS["bg"])
        dialog.resizable(False, False)
        dialog.attributes("-topmost", True)
        dialog.transient(self.root)
        dialog.grab_set()

        # Center on parent
        x = self.root.winfo_x() + (self.root.winfo_width() - 320) // 2
        y = self.root.winfo_y() + (self.root.winfo_height() - 380) // 2
        dialog.geometry(f"+{x}+{y}")

        tk.Label(dialog, text="⏱ 番茄钟设置", font=FONTS["title"],
                 bg=COLORS["bg"], fg=COLORS["fg"]).pack(pady=(15, 15))

        settings_frame = tk.Frame(dialog, bg=COLORS["bg"])
        settings_frame.pack(fill="both", expand=True, padx=25)

        # Helper to create labeled spinbox
        def make_spinner(parent, label, key, min_val, max_val, default_row):
            row = tk.Frame(parent, bg=COLORS["bg"])
            row.pack(fill="x", pady=5)
            tk.Label(row, text=label, font=FONTS["label"],
                     bg=COLORS["bg"], fg=COLORS["fg"],
                     width=18, anchor="w").pack(side="left")
            var = tk.IntVar(value=self.config[key])
            sb = tk.Spinbox(row, from_=min_val, to=max_val,
                            textvariable=var, width=5,
                            font=FONTS["label"],
                            bg=COLORS["card_bg"], fg=COLORS["fg"],
                            buttonbackground=COLORS["gray"],
                            relief="flat", bd=2,
                            justify="center")
            sb.pack(side="right")
            return var

        work_var = make_spinner(settings_frame, "工作时间 (分钟)", "work_minutes", 1, 120)
        short_var = make_spinner(settings_frame, "短休息 (分钟)", "short_break_minutes", 1, 30)
        long_var = make_spinner(settings_frame, "长休息 (分钟)", "long_break_minutes", 1, 60)
        pomo_var = make_spinner(settings_frame, "番茄数 → 长休息", "pomodoros_until_long_break", 1, 10)

        # Always on top toggle
        top_frame = tk.Frame(settings_frame, bg=COLORS["bg"])
        top_frame.pack(fill="x", pady=5)
        tk.Label(top_frame, text="窗口置顶", font=FONTS["label"],
                 bg=COLORS["bg"], fg=COLORS["fg"],
                 width=18, anchor="w").pack(side="left")
        top_var = tk.BooleanVar(value=self.config["always_on_top"])
        tk.Checkbutton(top_frame, variable=top_var,
                       bg=COLORS["bg"], fg=COLORS["fg"],
                       selectcolor=COLORS["card_bg"],
                       activebackground=COLORS["bg"],
                       cursor="hand2").pack(side="right")

        # Sound toggle
        sound_frame = tk.Frame(settings_frame, bg=COLORS["bg"])
        sound_frame.pack(fill="x", pady=5)
        tk.Label(sound_frame, text="完成提示音", font=FONTS["label"],
                 bg=COLORS["bg"], fg=COLORS["fg"],
                 width=18, anchor="w").pack(side="left")
        sound_var = tk.BooleanVar(value=self.config["sound_enabled"])
        tk.Checkbutton(sound_frame, variable=sound_var,
                       bg=COLORS["bg"], fg=COLORS["fg"],
                       selectcolor=COLORS["card_bg"],
                       activebackground=COLORS["bg"],
                       cursor="hand2").pack(side="right")

        # Save button
        def save_settings():
            self.config["work_minutes"] = max(1, work_var.get())
            self.config["short_break_minutes"] = max(1, short_var.get())
            self.config["long_break_minutes"] = max(1, long_var.get())
            self.config["pomodoros_until_long_break"] = max(1, pomo_var.get())
            self.config["always_on_top"] = top_var.get()
            self.config["sound_enabled"] = sound_var.get()

            self.root.attributes("-topmost", self.config["always_on_top"])
            self.save_config()

            # Update UI for new settings
            if self.state == "idle":
                self.time_remaining = self.get_mode_seconds(self.mode)
                self.update_display()
                self.draw_progress()

            # Rebuild pomodoro dots
            self.rebuild_dots()
            dialog.destroy()

        btn_frame = tk.Frame(settings_frame, bg=COLORS["bg"])
        btn_frame.pack(pady=(15, 10))

        tk.Button(btn_frame, text="保存", font=FONTS["button"],
                  bg=COLORS["accent"], fg="white",
                  relief="flat", bd=0, padx=25, pady=8,
                  cursor="hand2",
                  activebackground=COLORS["accent_dark"],
                  activeforeground="white",
                  command=save_settings).pack(side="left", padx=5)

        tk.Button(btn_frame, text="取消", font=FONTS["button"],
                  bg=COLORS["gray"], fg="white",
                  relief="flat", bd=0, padx=25, pady=8,
                  cursor="hand2",
                  command=dialog.destroy).pack(side="left", padx=5)

    def update_dots(self):
        """Update pomodoro dot fill state without rebuilding."""
        for i, dot in enumerate(self.pomodoro_dots):
            dot.delete("all")
            if i < self.pomodoro_count:
                dot.create_oval(2, 2, 12, 12, outline=COLORS["accent"], width=2,
                                fill=COLORS["accent"])
            else:
                dot.create_oval(2, 2, 12, 12, outline=COLORS["gray"], width=2,
                                fill=COLORS["bg"])

    def rebuild_dots(self):
        """Rebuild the pomodoro progress dots."""
        for dot in self.pomodoro_dots:
            dot.destroy()
        self.pomodoro_dots = []
        for i in range(self.config["pomodoros_until_long_break"]):
            dot = tk.Canvas(self.dots_frame, width=14, height=14,
                            bg=COLORS["bg"], highlightthickness=0)
            dot.pack(side="left", padx=3)
            color = COLORS["accent"] if i < self.pomodoro_count else COLORS["gray"]
            dot.create_oval(2, 2, 12, 12, outline=color, width=2,
                            fill=color if i < self.pomodoro_count else COLORS["bg"])
            self.pomodoro_dots.append(dot)

    # ── Window Management ────────────────────────────────────────

    def on_close(self):
        """Handle window close event — minimize to tray or quit."""
        self.save_config()
        self.root.destroy()

    def run(self):
        """Start the application main loop."""
        self.root.mainloop()


# ── Entry Point ──────────────────────────────────────────────────

def main():
    app = PomodoroTimer()
    app.run()


if __name__ == "__main__":
    main()
