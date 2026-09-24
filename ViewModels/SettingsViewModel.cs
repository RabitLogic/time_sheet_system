using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using KMH.RecordSheets.Data;
using KMH.RecordSheets.Models;

namespace KMH.RecordSheets.ViewModels;

/// <summary>饭点设置，改完点保存。</summary>
public partial class SettingsViewModel : BaseViewModel
{
    readonly SettingsRepository _settings;

    AppSettings _loaded = new();
    bool _initialized;
    bool _syncing;

    public SettingsViewModel(SettingsRepository settings) => _settings = settings;

    [ObservableProperty] private bool _lunchEnabled = true;
    [ObservableProperty] private TimeSpan _lunchStart = new(12, 0, 0);
    [ObservableProperty] private TimeSpan _lunchEnd = new(13, 0, 0);
    [ObservableProperty] private bool _dinnerEnabled;
    [ObservableProperty] private TimeSpan _dinnerStart = new(18, 0, 0);
    [ObservableProperty] private TimeSpan _dinnerEnd = new(19, 0, 0);
    [ObservableProperty] private string _statusMessage = string.Empty;

    public string DatabaseLocation => AppDatabase.DatabasePath;

    public async Task InitializeAsync()
    {
        if (_initialized)
        {
            return;
        }

        _initialized = true;
        _loaded = await _settings.GetAsync();

        var previous = _syncing;
        _syncing = true;
        try
        {
            LunchEnabled = _loaded.LunchEnabled;
            LunchStart = _loaded.LunchStart;
            LunchEnd = _loaded.LunchEnd;
            DinnerEnabled = _loaded.DinnerEnabled;
            DinnerStart = _loaded.DinnerStart;
            DinnerEnd = _loaded.DinnerEnd;
        }
        finally
        {
            _syncing = previous;
        }
    }

    partial void OnLunchEnabledChanged(bool value) => MarkDirty();

    partial void OnLunchStartChanged(TimeSpan value) => MarkDirty();

    partial void OnLunchEndChanged(TimeSpan value) => MarkDirty();

    partial void OnDinnerEnabledChanged(bool value) => MarkDirty();

    partial void OnDinnerStartChanged(TimeSpan value) => MarkDirty();

    partial void OnDinnerEndChanged(TimeSpan value) => MarkDirty();

    /// <summary>Switch/TimePicker 的初始化也会发一次事件，所以在这里只标脏，不直接落库。</summary>
    void MarkDirty()
    {
        if (!_syncing)
        {
            StatusMessage = "有未保存的改动";
        }
    }

    [RelayCommand]
    void ToggleLunch() => LunchEnabled = !LunchEnabled;

    [RelayCommand]
    void ToggleDinner() => DinnerEnabled = !DinnerEnabled;

    [RelayCommand]
    async Task SaveAsync()
    {
        _loaded.LunchEnabled = LunchEnabled;
        _loaded.LunchStart = LunchStart;
        _loaded.LunchEnd = LunchEnd;
        _loaded.DinnerEnabled = DinnerEnabled;
        _loaded.DinnerStart = DinnerStart;
        _loaded.DinnerEnd = DinnerEnd;

        await _settings.SaveAsync(_loaded);
        StatusMessage = $"已保存 · {DateTime.Now:HH:mm:ss}";
    }
}
