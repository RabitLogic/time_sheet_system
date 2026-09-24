namespace KMH.RecordSheets.Services;

/// <summary>界面显示格式，统一放这里。</summary>
public static class Format
{
    public static string Time(TimeSpan value) => value.ToString(@"hh\:mm");

    public static string Hours(double value) => value.ToString("0.##");

    public static string Money(double value) => value.ToString("0.00");

    public static string Number(double value) => value.ToString("0.##");

    public static string Date(DateTime value) => value.ToString("yyyy-MM-dd");

    public static string Month(int year, int month) => $"{year} 年 {month} 月";

    public static string Weekday(DateTime value) => value.DayOfWeek switch
    {
        DayOfWeek.Monday => "周一",
        DayOfWeek.Tuesday => "周二",
        DayOfWeek.Wednesday => "周三",
        DayOfWeek.Thursday => "周四",
        DayOfWeek.Friday => "周五",
        DayOfWeek.Saturday => "周六",
        _ => "周日",
    };
}
