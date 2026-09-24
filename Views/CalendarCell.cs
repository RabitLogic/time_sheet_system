using KMH.RecordSheets.ViewModels;
using Microsoft.Maui.Controls.Shapes;

namespace KMH.RecordSheets.Views;

/// <summary>日历一格：日期数字 + 有记录时的小圆点。</summary>
sealed class CalendarCell : Border
{
    static readonly Color Accent = Color.FromArgb("#512BD4");

    readonly Label _day;
    readonly Ellipse _dot;

    public CalendarCell(int day, Action<int> onTap)
    {
        Day = day;
        StrokeThickness = 0;
        StrokeShape = new RoundRectangle { CornerRadius = 8 };
        HeightRequest = 46;
        Padding = 0;
        Background = new SolidColorBrush(Colors.Transparent);

        // AutomationId 只能设一次，所以格子按当前月份重建
        if (day > 0)
        {
            AutomationId = $"day-{day}";
        }

        _day = new Label
        {
            FontSize = 15,
            HorizontalOptions = LayoutOptions.Center,
            HorizontalTextAlignment = TextAlignment.Center,
        };

        _dot = new Ellipse
        {
            WidthRequest = 6,
            HeightRequest = 6,
            HorizontalOptions = LayoutOptions.Center,
            IsVisible = false,
        };

        Content = new VerticalStackLayout
        {
            Spacing = 2,
            VerticalOptions = LayoutOptions.Center,
            Children = { _day, _dot },
        };

        var tap = new TapGestureRecognizer();
        tap.Tapped += (_, _) =>
        {
            if (Day > 0)
            {
                onTap(Day);
            }
        };
        GestureRecognizers.Add(tap);
    }

    public int Day { get; }

    public void Apply(DayCell cell)
    {
        if (cell.Day == 0)
        {
            IsVisible = false;
            return;
        }

        IsVisible = true;
        _day.Text = cell.Day.ToString();
        _dot.IsVisible = cell.HasRecord;

        if (cell.IsSelected)
        {
            Background = new SolidColorBrush(Accent);
            StrokeThickness = 0;
            _day.FontAttributes = FontAttributes.Bold;
            _day.TextColor = Colors.White;
            _dot.Fill = new SolidColorBrush(Colors.White);
        }
        else
        {
            Background = new SolidColorBrush(Colors.Transparent);
            StrokeThickness = cell.IsToday ? 1 : 0;
            Stroke = new SolidColorBrush(Accent);
            _day.FontAttributes = cell.IsToday ? FontAttributes.Bold : FontAttributes.None;

            if (cell.IsToday)
            {
                _day.SetAppThemeColor(Label.TextColorProperty, Accent, Color.FromArgb("#AC99EA"));
            }
            else
            {
                _day.ClearValue(Label.TextColorProperty);
            }

            _dot.Fill = new SolidColorBrush(Accent);
        }
    }
}
