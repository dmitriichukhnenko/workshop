"""Генератор вызовов трёх процедур IST04_Project для HeidiSQL."""
from datetime import datetime
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import tkinter as tk
from tkinter import filedialog, messagebox, ttk

EXTRA = Path(__file__).resolve().parent
INK, WINE, BG, MUTED = "#142f37", "#852444", "#f0f3f5", "#425f69"
EMPTY = "NULL"
SHOPS = ("1 · Москва", "2 · Химки", "3 · Санкт-Петербург", "4 · Гатчина", "50 · Краснодар")
CASHIERS = ("1 · Зимов", "2 · Новосёлова", "3 · Листопадов", "4 · Сафронова", "50 · Сурикова")
PRODUCTS = ("1 · Южная лоза", "41 · Каменный склон", "42 · Ночной бриз",
            "43 · Звёздный свет", "44 · Сезон дождей", "101 · Штопор складной",
            "102 · Пробка вакуумная", "105 · Воронка-аэратор")
CLIENTS = ("1 · Летунова", "2 · Куликов", "3 · Меркурьева", "4 · Нестеров",
           "11 · Без карты", "NULL · Без клиента")
JOBS = ("1 · Продавец-кассир", "2 · Логист", "3 · Администратор", "4 · Директор магазина",
        "5 · Товаровед", "6 · Кладовщик", "7 · Грузчик", "8 · Директор по рознице",
        "9 · Бухгалтер", "10 · Менеджер по закупкам", "11 · Руководитель сети",
        "12 · Руководитель закупок", "13 · Главный бухгалтер", "14 · Начальник логистики",
        "15 · Заведующий складом", "NULL · Все должности")
REGIONS = ("Москва", "Московская область", "Санкт-Петербург", "Ленинградская область",
           "Татарстан", "Нижегородская область", "Свердловская область",
           "Новосибирская область", "Ростовская область", "Краснодарский край")
VENDORS = ("Южный погреб", "Белая гряда", "Дороги вина", "Золотой склон", "Полярный ключ",
           "Дубовые ряды", "Морской склад", "Портовый купец", "Травы и ягоды", "Хмель и солод")


def filters(names):
    return (EMPTY,) + tuple(f"{i} · {name}" for i, name in enumerate(names, 1))


# Поля в порядке IN-параметров. Списки предлагают примеры из начального наполнения.
FIELDS = {
    "P1": [
        ("Дата", "2026-11-01", "date", (), "ГГГГ-ММ-ДД или NULL для сегодня"),
        ("Должность", JOBS[0], "int", JOBS, "Код 1–15 или NULL для всех"),
        ("Показывать", "1 · Работающих", "int", ("1 · Работающих", "0 · Всех", EMPTY), "1 или NULL для работающих, 0 для всех"),
    ],
    "P2": [
        ("Магазин", SHOPS[1], "int", SHOPS, "Код 1–50"),
        ("Кассир", CASHIERS[1], "int", CASHIERS, "Кассиры 1–50 в штате"),
        ("Товар", PRODUCTS[5], "int", PRODUCTS, "Коды 1–44 и 101–106"),
        ("Вид склада", "2 · Торговый зал", "int", ("1 · Основной", "2 · Торговый зал"), "Коды 1–10"),
        ("Количество", "2", "decimal", (), "Больше 0, до 3 знаков после запятой"),
        ("Клиент", CLIENTS[1], "int", CLIENTS, "Код 1–50 или NULL"),
        ("Дата и время", "2026-11-27 15:00:10", "time", (), "ГГГГ-ММ-ДД ЧЧ:ММ:СС или NULL"),
        ("Бонусы, %", "3", "decimal", (), "От 0 до 100, NULL без бонусов"),
    ],
    "P3": [
        ("Начало периода", "2026-10-02 00:00:00", "time", (), "Включительно"),
        ("Конец периода", "2026-10-02 23:59:59", "time", (), "До 366 дней, не позднее текущего момента"),
        ("Магазин", SHOPS[0], "int", (EMPTY, *SHOPS), "Код 1–50 или NULL для всей сети"),
        ("Регион", EMPTY, "int", filters(REGIONS), "Код 1–10 или NULL"),
        ("Поставщик", EMPTY, "int", filters(VENDORS), "Код 1–10 или NULL"),
        ("Режим", "RASCET", "mode", ("RASCET", "PROVEDENIE"), "Расчёт или проведение"),
    ],
}
TITLES = {"P1": "Штат на дату", "P2": "Продажа", "P3": "Закрытие периода"}
TIPS = {
    "P1": "Численность и фонд оплаты указаны в первой строке. На 1 ноября 2026 года в штате 50 кассиров с общим окладом 3 250 000 ₽.",
    "P2": "В результате видны чек, сумма, остаток и бонусы. Полный блок удаляет пробную продажу. Отдельный CALL сохраняет её.",
    "P3": "RASCET не меняет данные. За 2 октября 2026 года в магазине № 1 ожидается один чек на 799 ₽ без отклонений.",
}
PRESETS = {
    "P2": {
        "Химки · два штопора по акции": ("2", "2", "101", "2", "2", "2"),
        "Москва · 100 бутылок в запасе": ("1", "1", "1", "1", "1", "1"),
        "Санкт-Петербург · остаток 5": ("3", "3", "42", "1", "1", "3"),
        "Гатчина · остаток 50": ("4", "4", "43", "1", "1", "4"),
    },
    "P3": {
        "Магазин № 1 · 2 октября": ("2026-10-02 00:00:00", "2026-10-02 23:59:59", "1", EMPTY, EMPTY, "RASCET"),
        "Все магазины · август–ноябрь": ("2026-08-01 00:00:00", "2026-11-30 23:59:59", EMPTY, EMPTY, EMPTY, "RASCET"),
    },
}


def templates():
    raw = (EXTRA / "02_calls.sql").read_text(encoding="utf-8-sig")
    parts = re.split(r"(?m)^-- (P[123])\..*\n", raw)
    header = parts[0]
    result = {parts[i]: header + parts[i+1].strip() for i in (1, 3)}
    # Произвольный расчёт доступен отдельно от пошагового сценария.
    result["P3"] = (header + "CALL IST04_Project.sp_close_period(NULL, NULL, NULL, NULL, NULL, 'RASCET',\n"
                    "    @checks, @items, @sales, @diff, @errors, @warnings);")
    return result


def literal(value, kind):
    value = value.split(" · ", 1)[0].strip()
    if not value or value.upper() == EMPTY:
        return EMPTY, ""
    if kind in ("int", "decimal"):
        number = value.replace(",", ".")
        pattern = r"[+-]?[0-9]+" if kind == "int" else r"[+-]?[0-9]+(?:\.[0-9]+)?"
        if re.fullmatch(pattern, number):
            return number, ""
        error = "введите число или NULL"
    else:
        error = ""
        if kind in ("date", "time"):
            try:
                datetime.strptime(value, "%Y-%m-%d" if kind == "date" else "%Y-%m-%d %H:%M:%S")
            except ValueError:
                error = "проверьте дату и время" if kind == "time" else "проверьте дату"
    return "'" + value.replace("\\", "\\\\").replace("'", "''") + "'", error


def compose(template, key, values, detailed=False):
    match = re.search(r"CALL ([\w.]+)\(.*?(@\w+[^;]*)\);", template, re.S)
    procedure, outputs = match.groups()
    args, issues = [], []
    for (label, _, kind, _, _), raw in zip(FIELDS[key], values):
        param, error = literal(raw, kind)
        args.append(param)
        if error:
            issues.append(f"{label} — {error}")
    prefix = f"CALL {procedure}("
    sep = ", " if key == "P1" else ",\n    "
    call = prefix + ", ".join(args) + sep + outputs + ");"
    if key == "P3" and detailed:
        call = "SET @ist04_output = 'DETAIL';\n" + call
    return template.replace(match[0], call), call, next(iter(issues), "")


def heidi_path():
    for path in (shutil.which("heidisql.exe"),
                 Path(os.getenv("LOCALAPPDATA", "")) / "Programs/HeidiSQL/heidisql.exe",
                 Path(os.getenv("ProgramFiles", "")) / "HeidiSQL/heidisql.exe"):
        if path and Path(path).is_file():
            return str(path)
    return filedialog.askopenfilename(title="Выберите HeidiSQL", filetypes=[("HeidiSQL", "heidisql.exe")])


class Generator:
    def __init__(self, win):
        self.win, self.examples = win, templates()
        self.inputs, self.notes, self.key = {}, {}, None
        self.details = tk.BooleanVar(win, value=False)
        self.p3_mode = tk.StringVar(win, value="demo")
        self.p3_demo = (EXTRA / "04_p3_demo.sql").read_text(encoding="utf-8-sig")
        self.p3_restore = (EXTRA / "05_p3_restore.sql").read_text(encoding="utf-8-sig")
        self.steps = re.split(r"(?m)(?=^-- Шаг \d+\.)", self.p3_demo)[1:]
        self.manual = False
        self.tmp = tempfile.TemporaryDirectory(prefix="IST04_Project_")
        win.title("Генератор CALL  ·  IST04_Project")
        win.configure(bg=BG)
        win.geometry(f"{min(1110,win.winfo_screenwidth()-45)}x{min(805,win.winfo_screenheight()-90)}")
        win.minsize(910, 615)
        win.option_add("*Font", ("Segoe UI", 10))
        style = ttk.Style()
        style.theme_use("clam")
        style.configure("TButton", padding=(9, 5))
        style.configure("TCombobox", padding=4)
        style.configure("TEntry", padding=4)
        head = tk.Frame(win, bg=INK, padx=19, pady=11)
        head.pack(fill="x")
        tk.Label(head, text="Генератор CALL", font=("Segoe UI", 15, "bold"), bg=INK, fg="white").pack(side="left")
        tk.Label(head, text="IST04_Project    /    MariaDB 10.5", bg=INK, fg="#d0e7e5").pack(side="right")
        body = tk.Frame(win, bg=BG, padx=18, pady=12)
        body.pack(expand=True, fill="both")
        nav = tk.Frame(body, bg=BG)
        nav.pack(fill="x")
        self.tabs = {}
        for k, name in TITLES.items():
            b = tk.Button(nav, text=f"{k}   {name}", bd=0, padx=15, pady=7, cursor="hand2",
                          command=lambda tab=k: self.switch(tab))
            b.pack(side="left", padx=(0, 5))
            self.tabs[k] = b
        ttk.Button(nav, text="Вернуть пример", command=lambda: self.switch(self.key, True)).pack(side="right")
        self.params = tk.Frame(body, bg=BG)
        self.params.pack(fill="x", pady=(8, 3))
        self.tip = tk.Label(body, bg=BG, fg=INK, anchor="w", justify="left")
        self.tip.pack(fill="x", pady=5)
        body.bind("<Configure>", lambda e: self.tip.config(wraplength=max(530, e.width - 44)))
        bar = tk.Frame(body, bg=BG)
        bar.pack(fill="x", pady=(1, 6))
        self.legend = tk.Label(bar, bg=BG, fg=MUTED, anchor="w")
        self.legend.pack(side="left")
        self.edit = ttk.Button(bar, command=self.toggle)
        self.edit.pack(side="right")
        self.copy = ttk.Button(bar, text="Копировать CALL", command=self.copy_call)
        self.copy.pack(side="right", padx=8)
        code = tk.Frame(body, bg="white")
        code.pack(expand=True, fill="both")
        self.sql = tk.Text(code, width=1, height=6, font=("Consolas", 11), wrap="word", undo=True,
                           fg=INK, selectbackground="#bed9ee", padx=12, pady=10, bd=0)
        scroll = ttk.Scrollbar(code, command=self.sql.yview)
        scroll.pack(side="right", fill="y")
        self.sql.config(yscrollcommand=scroll.set)
        self.sql.pack(expand=True, fill="both")
        self.sql.tag_configure("call", foreground=WINE, background="#fff0f4", font=("Consolas", 11, "bold"))
        self.sql.bind("<Control-a>", lambda _: (self.sql.tag_add("sel", "1.0", "end-1c"), "break")[1])
        foot = tk.Frame(body, bg=BG)
        foot.pack(fill="x", pady=(10, 4))
        tk.Label(foot, text="Сеанс HeidiSQL", bg=BG, fg=INK).pack(side="left")
        self.session = ttk.Entry(foot, width=16)
        self.session.pack(side="left", padx=(6, 12))
        self.open_btn = tk.Button(foot, text="Открыть в HeidiSQL", bg=WINE, fg="white", bd=0,
                                  padx=15, pady=7, cursor="hand2", command=self.open_sql)
        self.open_btn.pack(side="right")
        self.all_sql = ttk.Button(foot, text="Копировать блок", command=self.copy_sql)
        self.all_sql.pack(side="right", padx=8)
        self.status = tk.Label(body, bg=BG, fg=MUTED, anchor="w", justify="left", font=("Segoe UI", 9))
        self.status.pack(fill="x")
        self.switch("P1")

    def current(self):
        return self.sql.get("1.0", "end-1c")

    def save(self):
        if self.key and self.manual:
            self.notes[self.key] = self.current()

    def switch(self, key, reset=False):
        self.save()
        self.key = key
        if reset:
            if key == "P3":
                self.details.set(False)
                self.p3_mode.set("demo")
            self.notes.pop(key, None)
            self.inputs.pop(key, None)
        self.manual = False
        self.show_form()

    def toggle(self):
        self.save()
        self.manual = not self.manual
        self.show_form()

    def show_form(self):
        for k, b in self.tabs.items():
            b.config(bg=WINE if self.key == k else "white", fg="white" if self.key == k else INK)
        for w in self.params.winfo_children():
            w.destroy()
        for col in range(4):
            self.params.columnconfigure(col, weight=0, uniform="")
        self.copy.config(text="Копировать CALL", command=self.copy_call)
        self.edit.config(state="normal")
        self.all_sql.config(text="Копировать блок")
        self.open_btn.config(text="Открыть в HeidiSQL")
        if self.manual:
            self.legend.config(text="Редактор SQL")
            self.tip.config(text="Текст сохраняется отдельно для каждой процедуры до закрытия окна.")
            self.edit.config(text="К параметрам")
            self.put(self.notes.get(self.key, self.current()))
            self.enable("")
            return
        offset = 0
        if self.key == "P3":
            modes = tk.Frame(self.params, bg=BG)
            modes.grid(row=0, column=0, columnspan=3, sticky="w", pady=4)
            for mode, label in (("demo", "Показ чека № 2032"), ("restore", "Восстановление"),
                                ("params", "Свои параметры")):
                ttk.Radiobutton(modes, text=label, variable=self.p3_mode, value=mode,
                                command=self.show_form).pack(side="left", padx=(0, 12))
            if self.p3_mode.get() != "params":
                self.show_p3_script(modes)
                return
            offset = 1
        self.edit.config(text="Мой SQL" if self.key in self.notes else "Изменить SQL")
        self.fields = []
        cols = 4 if self.key == "P2" else 3
        cols_data = FIELDS[self.key]
        data = self.inputs.get(self.key, [f[1] for f in cols_data])
        for i, (label, _, _, options, hint) in enumerate(cols_data):
            row, col = divmod(i, cols)
            self.params.columnconfigure(col, weight=1, uniform="p")
            cell = tk.Frame(self.params, bg=BG)
            cell.grid(row=row+offset, column=col, sticky="ew", padx=(0, 9), pady=(2, 4))
            tk.Label(cell, text=label, bg=BG, fg=INK, font=("Segoe UI", 10, "bold")).pack(anchor="w")
            v = tk.StringVar(value=data[i])
            self.fields.append(v)
            field = (ttk.Combobox(cell, values=options, textvariable=v, width=10)
                     if options else ttk.Entry(cell, textvariable=v, width=10))
            field.pack(fill="x")
            tk.Label(cell, text=hint, bg=BG, fg=MUTED, font=("Segoe UI", 9)).pack(anchor="w")
            v.trace_add("write", self.refresh)
        if self.key in PRESETS:
            row = tk.Frame(self.params, bg=BG)
            row.grid(row=2+offset, column=0, columnspan=cols, sticky="ew")
            tk.Label(row, text="Пример из базы", bg=BG, fg=MUTED).pack(side="left")
            preset = ttk.Combobox(row, state="readonly", values=list(PRESETS[self.key]), width=36)
            preset.pack(side="left", padx=8)
            preset.bind("<<ComboboxSelected>>", lambda _: self.fill(preset.get()))
            self.preset = preset
            if self.key == "P3":
                ttk.Checkbutton(row, text="Четыре отчёта по заданию", variable=self.details,
                                command=self.refresh).pack(side="left", padx=8)
        self.refresh()

    def show_p3_script(self, modes):
        demo = self.p3_mode.get() == "demo"
        self.call = ""
        self.enable("")
        self.edit.config(text="Изменить SQL", state="disabled")
        self.copy.config(state="disabled")
        self.legend.config(text="04_p3_demo.sql" if demo else "05_p3_restore.sql")
        if demo:
            self.tip.config(text="Откройте весь файл в одной вкладке HeidiSQL или копируйте шаги по очереди. "
                                 "После шага 2 понадобится восстановление.")
            labels = [". ".join(step[3:].split(". ", 2)[:2]) for step in self.steps]
            picker = ttk.Combobox(modes, state="readonly", width=36, values=labels)
            picker.pack(side="left")
            picker.current(0)
            picker.bind("<<ComboboxSelected>>", lambda _: self.put(self.steps[picker.current()]))
            self.put(self.steps[0])
            self.all_sql.config(text="Копировать шаг")
            self.open_btn.config(text="Открыть все шаги в HeidiSQL")
            self.copy.config(text="Копировать все шаги", state="normal",
                             command=lambda: self.copy_text(self.p3_demo))
            self.status.config(text="Выполняйте только выделенный шаг, включая строки DELIMITER.")
        else:
            self.put(self.p3_restore)
            self.all_sql.config(text="Копировать файл")
            self.tip.config(text="Выполните файл целиком после показа или остановки на шаге 2–5. "
                                 "Можно использовать новое подключение.")
            self.status.config(text="Ожидаем оплату 702 ₽ и пустую дату проведения.")

    def fill(self, name):
        for i, value in enumerate(PRESETS[self.key][name]):
            options = FIELDS[self.key][i][3]
            self.fields[i].set(next((s for s in options if s.split(" · ")[0] == value), value))
        self.preset.set(name)

    def put(self, text):
        self.sql.config(state="normal")
        self.sql.delete("1.0", "end")
        self.sql.insert("1.0", text)
        self.sql.edit_reset()
        self.sql.mark_set("insert", "1.0")
        self.sql.see("1.0")
        if not self.manual and self.call:
            i = text.index(self.call)
            self.sql.tag_add("call", f"1.0+{i}c", f"1.0+{i+len(self.call)}c")
        if not self.manual:
            self.sql.config(state="disabled")

    def refresh(self, *_):
        values = [v.get() for v in self.fields]
        self.inputs[self.key] = values
        if self.key in PRESETS:
            codes = tuple(v.split(" · ", 1)[0].strip() or EMPTY for v in values)
            name = next((name for name, items in PRESETS[self.key].items()
                         if codes[:len(items)] == items), "Свои параметры")
            self.preset.set(name)
        detailed = self.key == "P3" and self.details.get()
        self.legend.config(text="Позиции, магазины, ABC и события" if detailed else "Результат вызова в одной таблице")
        sql, self.call, error = compose(self.examples[self.key], self.key, values, detailed)
        self.put(sql)
        tip = TIPS[self.key]
        if self.key == "P3" and values[-1].strip() == "PROVEDENIE":
            tip = "Проведение исправит суммы и отметит чеки как проведённые. Для предварительной сверки выберите RASCET."
        if detailed:
            tip += " Заполненные OUT-параметры доступны в этом же подключении."
        self.tip.config(text=tip)
        self.enable(error)

    def enable(self, error):
        state = "disabled" if error else "normal"
        self.copy.config(state="disabled" if self.manual else state)
        self.all_sql.config(state=state)
        self.open_btn.config(state=state)
        self.status.config(text=error or "Сеанс можно оставить пустым. SQL откроется во вкладке. Для выполнения нажмите F9 в HeidiSQL.",
                           fg=WINE if error else MUTED)

    def copy_text(self, text):
        self.win.clipboard_clear()
        self.win.clipboard_append(text)
        self.status.config(text="Скопировано. Вставьте SQL в новую вкладку HeidiSQL.", fg=INK)

    def copy_call(self):
        self.copy_text(self.call)

    def copy_sql(self):
        self.copy_text(self.current())

    def open_sql(self):
        exe = heidi_path()
        # PREPARE и переменные шагов P3 существуют только в одном подключении.
        demo = self.key == "P3" and self.p3_mode.get() == "demo"
        sql = self.p3_demo if demo else self.current()
        if not exe or not sql.strip():
            return
        args = [exe]
        if self.session.get().strip():
            args.append("-d=" + self.session.get().strip())
        try:
            with tempfile.NamedTemporaryFile(mode="w", encoding="utf-8-sig", prefix=self.key+"_",
                                             suffix=".sql", dir=self.tmp.name, delete=False) as f:
                f.write(sql.rstrip() + "\n")
            subprocess.Popen([*args, f.name])
            tip = ("Файл открыт. Выполняйте только выделенный шаг в том же подключении."
                   if demo
                   else "Файл передан в HeidiSQL. Проверьте подключение и текст перед F9.")
            self.status.config(text=tip, fg=INK)
        except OSError as exc:
            messagebox.showerror("HeidiSQL", str(exc))


if __name__ == "__main__":
    root = tk.Tk()
    try:
        app = Generator(root)
    except OSError as exc:
        messagebox.showerror("Генератор CALL", f"Проверьте SQL-файлы рядом со скриптом.\n{exc}")
        root.destroy()
    else:
        root.mainloop()
