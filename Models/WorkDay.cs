using SQLite;

namespace KMH.RecordSheets.Models;

/// <summary>某月某天的记录：存「自午夜起的分钟数」，空表示没填时间。</summary>
[Table("WorkDays")]
public class WorkDay
{
    [PrimaryKey, AutoIncrement]
    public int Id { get; set; }

    [Indexed("IX_WorkDays_Date", 1, Unique = true)]
    public int Year { get; set; }

    [Indexed("IX_WorkDays_Date", 2, Unique = true)]
    public int Month { get; set; }

    [Indexed("IX_WorkDays_Date", 3, Unique = true)]
    public int Day { get; set; }

    public int? StartMinutes { get; set; }

    public int? EndMinutes { get; set; }

    /// <summary>按天模式下只要标了上班就算数，可以没有时间。</summary>
    public bool Worked { get; set; }

    [Ignore]
    public bool HasRecord => Worked || StartMinutes is not null || EndMinutes is not null;

    [Ignore]
    public bool HasTimes => StartMinutes is not null && EndMinutes is not null;

    [Ignore]
    public TimeSpan Start => TimeSpan.FromMinutes(StartMinutes ?? 0);

    [Ignore]
    public TimeSpan End => TimeSpan.FromMinutes(EndMinutes ?? 0);

    public static WorkDay From(int year, int month, int day, TimeSpan? start, TimeSpan? end, bool worked = false) => new()
    {
        Year = year,
        Month = month,
        Day = day,
        StartMinutes = start is null ? null : (int)start.Value.TotalMinutes,
        EndMinutes = end is null ? null : (int)end.Value.TotalMinutes,
        Worked = worked,
    };
}
