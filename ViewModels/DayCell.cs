namespace KMH.RecordSheets.ViewModels;

/// <summary>日历格里显示的状态，Day 为 0 表示补位的空格。</summary>
public sealed class DayCell
{
    public required int Day { get; init; }

    public required bool HasRecord { get; init; }

    public required bool IsSelected { get; init; }

    public required bool IsToday { get; init; }
}
