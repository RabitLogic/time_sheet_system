namespace KMH.RecordSheets.Models;

/// <summary>饭点区间。End 小于 Start 表示跨天。</summary>
public readonly record struct MealWindow(string Name, TimeSpan Start, TimeSpan End);
