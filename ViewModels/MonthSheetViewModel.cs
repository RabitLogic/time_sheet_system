using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using KMH.RecordSheets.Data;
using KMH.RecordSheets.Models;
using KMH.RecordSheets.Services;
using Microsoft.Maui.ApplicationModel.DataTransfer;
using Microsoft.Maui.Storage;

namespace KMH.RecordSheets.ViewModels;

/// <summary>一张月度工时表：表头、月历、当天详情、报销与汇总。</summary>
public partial class MonthSheetViewModel : BaseViewModel
{
    const int CellCount = 42;
    static readonly TimeSpan DefaultStart = new(8, 0, 0);
    static readonly TimeSpan DefaultEnd = new(17, 0, 0);

    readonly MonthSheetRepository _repository;
    readonly ExpenseRepository _expenses;
    readonly SettingsRepository _settings;
    readonly Dictionary<int, WorkDay> _days = new();

    MonthSheet _sheet = new();
    AppSettings _appSettings = new();
    CancellationTokenSource? _headerSaveDelay;
    bool _syncing;
    double _dayHours;
    double _dayPrice;
    double _totalHours;
    double _totalPrice;
    double _totalExpense;
    double _netPay;

    public MonthSheetViewModel(MonthSheetRepository repository, ExpenseRepository expenses, SettingsRepository settings)
    {
        _repository = repository;
        _expenses = expenses;
        _settings = settings;
    }

    /// <summary>日历需要重画时触发。</summary>
    public event EventHandler? CalendarChanged;

    public IReadOnlyList<DayCell> Cells { get; private set; } = [];

    public ObservableCollection<ExpenseItem> ExpenseItems { get; } = new();

    /// <summary>年月组成的标识，换月时用来判断日历要不要重建。</summary>
    public int MonthKey => _sheet.Year * 100 + _sheet.Month;

    public bool IsByTime => !ByDay;

    [ObservableProperty] private string _name = string.Empty;
    [ObservableProperty] private string _project = string.Empty;
    [ObservableProperty] private string _subject = string.Empty;
    [ObservableProperty] private string _rateText = string.Empty;
    [ObservableProperty] private string _deductionText = string.Empty;
    [ObservableProperty] private string _dailyRateText = string.Empty;
    [ObservableProperty] private string _monthText = string.Empty;
    [ObservableProperty] private string _modeButtonText = string.Empty;
    [ObservableProperty] private string _formulaHint = string.Empty;

    [ObservableProperty] private bool _byDay;

    [ObservableProperty] private int _selectedDay = 1;
    [ObservableProperty] private string _dayTitle = string.Empty;
    [ObservableProperty] private string _dayHint = string.Empty;
    [ObservableProperty] private bool _dayWorked;
    [ObservableProperty] private string _dayWorkedButtonText = string.Empty;
    [ObservableProperty] private TimeSpan _dayStart = DefaultStart;
    [ObservableProperty] private TimeSpan _dayEnd = DefaultEnd;
    [ObservableProperty] private string _dayHoursText = string.Empty;
    [ObservableProperty] private string _dayPriceText = string.Empty;
    [ObservableProperty] private string _shiftText = string.Empty;
    [ObservableProperty] private bool _showShift;

    [ObservableProperty] private DateTime _newExpenseDate = DateTime.Today;
    [ObservableProperty] private string _newExpenseReason = string.Empty;
    [ObservableProperty] private string _newExpenseAmountText = string.Empty;
    [ObservableProperty] private string _expenseTotalText = string.Empty;

    [ObservableProperty] private bool _showMoney = true;
    [ObservableProperty] private string _moneyToggleText = "🙈 隐藏金额";
    [ObservableProperty] private string _totalFirstLabel = string.Empty;
    [ObservableProperty] private string _labourTotalLabel = string.Empty;
    [ObservableProperty] private string _totalHoursText = string.Empty;
    [ObservableProperty] private string _totalPriceText = string.Empty;
    [ObservableProperty] private string _totalDeductionText = string.Empty;
    [ObservableProperty] private string _netPayText = string.Empty;

    public async Task LoadAsync()
    {
        IsBusy = true;
        try
        {
            _appSettings = await _settings.GetAsync();

            var firstLoad = _sheet.Id == 0;
            var year = firstLoad ? DateTime.Today.Year : _sheet.Year;
            var month = firstLoad ? DateTime.Today.Month : _sheet.Month;

            await LoadSheetAsync(year, month, firstLoad ? DateTime.Today.Day : SelectedDay);
        }
        finally
        {
            IsBusy = false;
        }
    }

    async Task LoadSheetAsync(int year, int month, int selectDay)
    {
        var previous = _syncing;
        _syncing = true;
        try
        {
            _sheet = await _repository.GetOrCreateSheetAsync(year, month);
            await ReloadDaysAsync();
            await ReloadExpensesAsync();

            Name = _sheet.Name;
            Project = _sheet.Project;
            Subject = _sheet.Subject;
            RateText = Format.Number(_sheet.Rate);
            DeductionText = Format.Number(_sheet.Deduction);
            DailyRateText = Format.Number(_sheet.DailyRate);
            ByDay = _sheet.ByDay;
            MonthText = Format.Month(year, month);
            NewExpenseDate = new DateTime(year, month, 1);
            SelectedDay = selectDay;
        }
        finally
        {
            _syncing = previous;
        }

        RefreshAll();
    }

    async Task ReloadDaysAsync()
    {
        _days.Clear();
        foreach (var day in await _repository.GetDaysAsync(_sheet.Year, _sheet.Month))
        {
            _days[day.Day] = day;
        }
    }

    async Task ReloadExpensesAsync()
    {
        _totalExpense = 0;
        ExpenseItems.Clear();

        foreach (var expense in await _expenses.GetByMonthAsync(_sheet.Year, _sheet.Month))
        {
            _totalExpense += expense.Amount;
            ExpenseItems.Add(new ExpenseItem { Expense = expense, DeleteCommand = DeleteExpenseCommand });
        }
    }

    void RefreshAll()
    {
        UpdateModeTexts();
        RefreshDayDetail();
        RefreshSummary();
        RefreshCells();
    }

    void UpdateModeTexts()
    {
        ModeButtonText = ByDay ? "⇄ 计工方式：按天" : "⇄ 计工方式：按时间";
        TotalFirstLabel = ByDay ? "上班天数" : "总工时";
        LabourTotalLabel = ByDay ? "日薪合计" : "工时工价";
        FormulaHint = ByDay
            ? $"工资 = 上班天数 × 日薪 {Format.Money(_sheet.DailyRate)} 元/天，不看工时"
            : MealHint();
    }

    string MealHint()
    {
        var windows = _appSettings.GetMealWindows().ToList();
        if (windows.Count == 0)
        {
            return "工时 =（下班 − 上班），未启用饭点扣除";
        }

        var text = string.Join("、", windows.Select(w => $"{w.Name} {Format.Time(w.Start)}-{Format.Time(w.End)}"));
        return $"工时 =（下班 − 上班）− 饭点重叠：{text}";
    }

    void RefreshDayDetail()
    {
        var recorded = _days.TryGetValue(SelectedDay, out var record);
        var hasTimes = recorded && record!.HasTimes;

        var previous = _syncing;
        _syncing = true;
        try
        {
            DayWorked = recorded;
            DayStart = hasTimes ? record!.Start : DefaultStart;
            DayEnd = hasTimes ? record!.End : DefaultEnd;
        }
        finally
        {
            _syncing = previous;
        }

        var date = new DateTime(_sheet.Year, _sheet.Month, SelectedDay);
        DayTitle = $"{Format.Date(date)} {Format.Weekday(date)}";
        DayHint = recorded ? "已记录" : ByDay ? "休班" : "未记录 · 选好时间自动保存";
        DayWorkedButtonText = recorded ? "⛔ 标记为休班" : "✅ 标记为上班";

        ShowShift = hasTimes;
        ShiftText = hasTimes && record!.End < record.Start ? "夜班" : "白班";

        _dayHours = recorded && !ByDay
            ? WorkHourCalculator.GetNetHours(record!.Start, record.End, _appSettings.GetMealWindows())
            : 0;
        _dayPrice = recorded ? (ByDay ? _sheet.DailyRate : _dayHours * _sheet.Rate) : 0;

        DayHoursText = recorded ? $"{Format.Hours(_dayHours)} 小时" : "—";
        RefreshMoney();
    }

    void RefreshSummary()
    {
        _totalHours = 0;
        _totalPrice = 0;

        var meals = _appSettings.GetMealWindows().ToList();
        foreach (var record in _days.Values)
        {
            if (ByDay)
            {
                // 按天只看天数，一天一笔日薪
                _totalPrice += _sheet.DailyRate;
                continue;
            }

            var hours = WorkHourCalculator.GetNetHours(record.Start, record.End, meals);
            _totalHours += hours;
            _totalPrice += hours * _sheet.Rate;
        }

        _netPay = Math.Max(0, _totalPrice + _totalExpense - _sheet.Deduction);
        TotalHoursText = ByDay ? $"{_days.Count} 天" : $"{Format.Hours(_totalHours)} 小时";
        TotalDeductionText = $"{Format.Money(_sheet.Deduction)} 元";
        RefreshMoney();
    }

    void RefreshMoney()
    {
        MoneyToggleText = ShowMoney ? "🙈 隐藏金额" : "👁 显示金额";
        DayPriceText = ShowMoney ? $"{Format.Money(_dayPrice)} 元" : "••••";
        TotalPriceText = ShowMoney ? $"{Format.Money(_totalPrice)} 元" : "••••";
        ExpenseTotalText = ShowMoney ? $"{Format.Money(_totalExpense)} 元" : "••••";
        NetPayText = ShowMoney ? $"{Format.Money(_netPay)} 元" : "••••";
    }

    void RefreshCells()
    {
        var cells = new List<DayCell>(CellCount);
        var offset = ((int)new DateTime(_sheet.Year, _sheet.Month, 1).DayOfWeek + 6) % 7;

        for (var i = 0; i < offset; i++)
        {
            cells.Add(BlankCell);
        }

        var dayCount = DateTime.DaysInMonth(_sheet.Year, _sheet.Month);
        var today = DateTime.Today;

        for (var day = 1; day <= dayCount; day++)
        {
            cells.Add(new DayCell
            {
                Day = day,
                HasRecord = _days.ContainsKey(day),
                IsSelected = day == SelectedDay,
                IsToday = today.Year == _sheet.Year && today.Month == _sheet.Month && today.Day == day,
            });
        }

        while (cells.Count < CellCount)
        {
            cells.Add(BlankCell);
        }

        Cells = cells;
        CalendarChanged?.Invoke(this, EventArgs.Empty);
    }

    static DayCell BlankCell => new() { Day = 0, HasRecord = false, IsSelected = false, IsToday = false };

    partial void OnNameChanged(string value) => ScheduleHeaderSave();

    partial void OnProjectChanged(string value) => ScheduleHeaderSave();

    partial void OnSubjectChanged(string value) => ScheduleHeaderSave();

    partial void OnRateTextChanged(string value) => ScheduleHeaderSave();

    partial void OnDeductionTextChanged(string value) => ScheduleHeaderSave();

    partial void OnDailyRateTextChanged(string value)
    {
        UpdateModeTexts();
        ScheduleHeaderSave();
    }

    partial void OnByDayChanged(bool value)
    {
        OnPropertyChanged(nameof(IsByTime));
        UpdateModeTexts();

        if (!_syncing)
        {
            ScheduleHeaderSave();
            RefreshDayDetail();
            RefreshSummary();
        }
    }

    partial void OnShowMoneyChanged(bool value) => RefreshMoney();

    partial void OnSelectedDayChanged(int value)
    {
        RefreshDayDetail();
        RefreshCells();
    }

    partial void OnDayStartChanged(TimeSpan value) => ApplyTimeEdit();

    partial void OnDayEndChanged(TimeSpan value) => ApplyTimeEdit();

    partial void OnDayWorkedChanged(bool value) => ApplyWorkedEdit();

    void ApplyTimeEdit()
    {
        if (_syncing)
        {
            return;
        }

        _days[SelectedDay] = WorkDay.From(_sheet.Year, _sheet.Month, SelectedDay, DayStart, DayEnd, worked: true);
        _ = SaveDaysAsync();
    }

    /// <summary>按天模式的「当天上班」开关：打开建档（保留已有时间），关掉删档。</summary>
    void ApplyWorkedEdit()
    {
        if (_syncing)
        {
            return;
        }

        if (DayWorked)
        {
            var existing = _days.GetValueOrDefault(SelectedDay);
            var start = existing is { HasTimes: true } ? existing.Start : (TimeSpan?)null;
            var end = existing is { HasTimes: true } ? existing.End : (TimeSpan?)null;
            _days[SelectedDay] = WorkDay.From(_sheet.Year, _sheet.Month, SelectedDay, start, end, worked: true);
        }
        else
        {
            _days.Remove(SelectedDay);
        }

        _ = SaveDaysAsync();
    }

    async Task SaveDaysAsync()
    {
        await _repository.SaveDaysAsync(_sheet.Year, _sheet.Month, _days.Values);
        RefreshDayDetail();
        RefreshSummary();
        RefreshCells();
    }

    void ScheduleHeaderSave()
    {
        if (_syncing)
        {
            return;
        }

        _headerSaveDelay?.Cancel();
        var delay = new CancellationTokenSource();
        _headerSaveDelay = delay;
        _ = SaveHeaderLaterAsync(delay.Token);
    }

    async Task SaveHeaderLaterAsync(CancellationToken token)
    {
        try
        {
            await Task.Delay(400, token);
        }
        catch (TaskCanceledException)
        {
            return;
        }

        if (!token.IsCancellationRequested)
        {
            await SaveHeaderAsync();
        }
    }

    async Task SaveHeaderAsync()
    {
        _headerSaveDelay?.Cancel();

        _sheet.Name = Name.Trim();
        _sheet.Project = Project.Trim();
        _sheet.Subject = Subject.Trim();
        _sheet.Rate = Parse(RateText, _sheet.Rate);
        _sheet.Deduction = Parse(DeductionText, _sheet.Deduction);
        _sheet.ByDay = ByDay;

        var dailyRate = Parse(DailyRateText, 0);
        if (dailyRate > 0)
        {
            _sheet.DailyRate = dailyRate;
        }

        await _repository.SaveSheetAsync(_sheet);
        RefreshSummary();
        RefreshDayDetail();
    }

    static double Parse(string text, double fallback)
        => double.TryParse(text, out var value) && value >= 0 ? value : fallback;

    [RelayCommand]
    void ToggleMode() => ByDay = !ByDay;

    [RelayCommand]
    void ToggleDayWorked() => DayWorked = !DayWorked;

    [RelayCommand]
    async Task PreviousMonthAsync()
    {
        var year = _sheet.Month == 1 ? _sheet.Year - 1 : _sheet.Year;
        var month = _sheet.Month == 1 ? 12 : _sheet.Month - 1;
        await SaveHeaderAsync();
        await LoadSheetAsync(year, month, 1);
    }

    [RelayCommand]
    async Task NextMonthAsync()
    {
        var year = _sheet.Month == 12 ? _sheet.Year + 1 : _sheet.Year;
        var month = _sheet.Month == 12 ? 1 : _sheet.Month + 1;
        await SaveHeaderAsync();
        await LoadSheetAsync(year, month, 1);
    }

    [RelayCommand]
    void SelectDay(int day) => SelectedDay = Math.Clamp(day, 1, DateTime.DaysInMonth(_sheet.Year, _sheet.Month));

    [RelayCommand]
    async Task ClearDayAsync()
    {
        if (_days.Remove(SelectedDay))
        {
            await SaveDaysAsync();
        }
    }

    [RelayCommand]
    void ToggleMoney() => ShowMoney = !ShowMoney;

    [RelayCommand]
    async Task AddExpenseAsync()
    {
        if (!double.TryParse(NewExpenseAmountText, out var amount) || amount <= 0)
        {
            await Shell.Current.DisplayAlertAsync("报销", "金额请填大于 0 的数字", "知道了");
            return;
        }

        await _expenses.SaveAsync(new Expense
        {
            Year = _sheet.Year,
            Month = _sheet.Month,
            Date = NewExpenseDate.Date,
            Reason = NewExpenseReason.Trim(),
            Amount = amount,
        });

        NewExpenseReason = string.Empty;
        NewExpenseAmountText = string.Empty;

        await ReloadExpensesAsync();
        RefreshSummary();
    }

    [RelayCommand]
    async Task DeleteExpenseAsync(ExpenseItem item)
    {
        await _expenses.DeleteAsync(item.Expense.Id);
        await ReloadExpensesAsync();
        RefreshSummary();
    }

    [RelayCommand]
    async Task OpenSettingsAsync() => await Shell.Current.GoToAsync(Routes.Settings);

    [RelayCommand]
    async Task ExportAsync()
    {
        if (IsBusy)
        {
            return;
        }

        IsBusy = true;
        try
        {
            await SaveHeaderAsync();

            var expenses = ExpenseItems.Select(item => item.Expense).ToList();
            var bytes = ExcelExporter.Build(_sheet, _days.Values.ToList(), _appSettings.GetMealWindows().ToList(), expenses);
            var fileName = $"工时表_{_sheet.Year}{_sheet.Month:00}.xlsx";
            var path = Path.Combine(FileSystem.CacheDirectory, fileName);

            await File.WriteAllBytesAsync(path, bytes);
            await Share.Default.RequestAsync(new ShareFileRequest
            {
                Title = fileName,
                File = new ShareFile(path),
            });
        }
        catch (Exception ex)
        {
            await Shell.Current.DisplayAlertAsync("导出失败", ex.Message, "知道了");
        }
        finally
        {
            IsBusy = false;
        }
    }
}
