using KMH.RecordSheets.ViewModels;
using Microsoft.Maui.ApplicationModel;

namespace KMH.RecordSheets.Views;

public partial class SheetPage : ContentPage
{
    const int Columns = 7;
    const int CellRows = 6;
    static readonly DayCell Blank = new() { Day = 0, HasRecord = false, IsSelected = false, IsToday = false };

    readonly MonthSheetViewModel _viewModel;
    readonly List<CalendarCell> _cells = new();

    int _builtMonth;

    public SheetPage()
    {
        InitializeComponent();
        BindingContext = _viewModel = ServiceHelper.GetRequiredService<MonthSheetViewModel>();

        _viewModel.CalendarChanged += OnCalendarChanged;
    }

    protected override async void OnAppearing()
    {
        base.OnAppearing();
        await _viewModel.LoadAsync();
        SyncCalendar();
    }

    void BuildHeaders()
    {
        string[] headers = ["一", "二", "三", "四", "五", "六", "日"];

        for (var column = 0; column < Columns; column++)
        {
            var label = new Label
            {
                Text = headers[column],
                FontSize = 12,
                HorizontalOptions = LayoutOptions.Center,
                HorizontalTextAlignment = TextAlignment.Center,
            };
            label.SetAppThemeColor(Label.TextColorProperty, Color.FromArgb("#6E6E6E"), Color.FromArgb("#C8C8C8"));
            CalendarGrid.Add(label, column, 0);
        }
    }

    /// <summary>格子上的 AutomationId 只能设一次，换月时整片重建。</summary>
    void RebuildCalendar(IReadOnlyList<DayCell> cells)
    {
        _builtMonth = _viewModel.MonthKey;
        CalendarGrid.Children.Clear();
        _cells.Clear();
        BuildHeaders();

        for (var index = 0; index < Columns * CellRows; index++)
        {
            var day = index < cells.Count ? cells[index].Day : 0;
            var cell = new CalendarCell(day, OnDayTapped);
            _cells.Add(cell);
            CalendarGrid.Add(cell, index % Columns, index / Columns + 1);
        }
    }

    void OnDayTapped(int day) => _viewModel.SelectDayCommand.Execute(day);

    void OnCalendarChanged(object? sender, EventArgs e)
    {
        if (MainThread.IsMainThread)
        {
            SyncCalendar();
        }
        else
        {
            MainThread.BeginInvokeOnMainThread(SyncCalendar);
        }
    }

    void SyncCalendar()
    {
        var cells = _viewModel.Cells;
        if (_viewModel.MonthKey != _builtMonth)
        {
            RebuildCalendar(cells);
        }

        for (var index = 0; index < _cells.Count; index++)
        {
            _cells[index].Apply(index < cells.Count ? cells[index] : Blank);
        }
    }
}
