using SQLite;

namespace KMH.RecordSheets.Models;

/// <summary>饭点设置，整张表只有一行。</summary>
[Table("AppSettings")]
public class AppSettings
{
    public const int SingletonId = 1;

    [PrimaryKey]
    public int Id { get; set; } = SingletonId;

    public bool LunchEnabled { get; set; } = true;
    public TimeSpan LunchStart { get; set; } = new(12, 0, 0);
    public TimeSpan LunchEnd { get; set; } = new(13, 0, 0);

    public bool DinnerEnabled { get; set; }
    public TimeSpan DinnerStart { get; set; } = new(18, 0, 0);
    public TimeSpan DinnerEnd { get; set; } = new(19, 0, 0);

    public IEnumerable<MealWindow> GetMealWindows()
    {
        if (LunchEnabled)
        {
            yield return new MealWindow("午餐", LunchStart, LunchEnd);
        }

        if (DinnerEnabled)
        {
            yield return new MealWindow("晚餐", DinnerStart, DinnerEnd);
        }
    }

    public AppSettings Clone() => (AppSettings)MemberwiseClone();
}
