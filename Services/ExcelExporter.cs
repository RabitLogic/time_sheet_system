using ClosedXML.Excel;
using KMH.RecordSheets.Models;

namespace KMH.RecordSheets.Services;

/// <summary>按《科沐恒外包人员工时.xlsx》的布局与样式生成 xlsx，报销另起一行。</summary>
public static class ExcelExporter
{
    const int Columns = 6;
    const string Title = "外包人员考勤表";
    const int HeaderRow = 7;
    const int FirstDayRow = HeaderRow + 1;

    public static byte[] Build(
        MonthSheet sheet,
        IReadOnlyList<WorkDay> days,
        IReadOnlyList<MealWindow> meals,
        IReadOnlyList<Expense> expenses)
    {
        var dayCount = DateTime.DaysInMonth(sheet.Year, sheet.Month);
        var records = days.Where(d => d.HasRecord).ToDictionary(d => d.Day);
        var lastRow = FirstDayRow + dayCount - 1;

        var hours = new Dictionary<int, double>();
        var prices = new Dictionary<int, double>();
        var totalPrice = 0d;

        foreach (var (day, record) in records)
        {
            // 按天模式不看工时，一天一笔日薪
            var value = sheet.ByDay ? 0 : WorkHourCalculator.GetNetHours(record.Start, record.End, meals);
            var price = sheet.ByDay ? sheet.DailyRate : value * sheet.Rate;
            hours[day] = value;
            prices[day] = price;
            totalPrice += price;
        }

        var totalExpense = expenses.Sum(e => e.Amount);

        using var workbook = new XLWorkbook();
        var worksheet = workbook.Worksheets.Add(SheetName(sheet.Name));

        worksheet.Cell(1, 1).Value = Title;
        worksheet.Cell(2, 1).Value = "项目名称";
        worksheet.Cell(2, 2).Value = sheet.Project;
        worksheet.Cell(3, 1).Value = "主体名称";
        worksheet.Cell(3, 2).Value = sheet.Subject;
        worksheet.Cell(4, 1).Value = sheet.ByDay ? "日薪" : "工价";
        worksheet.Cell(4, 2).Value = sheet.ByDay
            ? $"{Format.Number(sheet.DailyRate)}/天"
            : $"{Format.Number(sheet.Rate)}/H";
        worksheet.Cell(4, 4).Value = "姓名";
        worksheet.Cell(4, 5).Value = sheet.Name;
        worksheet.Cell(5, 1).Value = "扣款";
        worksheet.Cell(5, 2).Value = sheet.Deduction;
        worksheet.Cell(5, 4).Value = "实发";
        worksheet.Cell(5, 5).Value = Math.Max(0, totalPrice + totalExpense - sheet.Deduction);
        worksheet.Cell(6, 1).Value = "报销";
        worksheet.Cell(6, 2).Value = totalExpense;

        string[] header = ["序号", "日期", "上班时间", "下班时间", "工时", "价格"];
        for (var column = 1; column <= Columns; column++)
        {
            worksheet.Cell(HeaderRow, column).Value = header[column - 1];
        }

        for (var day = 1; day <= dayCount; day++)
        {
            var row = day + HeaderRow;
            worksheet.Cell(row, 1).Value = day;

            if (!records.TryGetValue(day, out var record))
            {
                continue;
            }

            // 按天模式没有具体时间，只写日期和工时
            worksheet.Cell(row, 2).Value = new DateTime(sheet.Year, sheet.Month, day);

            if (record.HasTimes)
            {
                worksheet.Cell(row, 3).Value = record.Start.TotalMinutes / 1440.0;
                worksheet.Cell(row, 4).Value = record.End.TotalMinutes / 1440.0;
                worksheet.Cell(row, 3).Style.NumberFormat.Format = "h:mm";
                worksheet.Cell(row, 4).Style.NumberFormat.Format = "h:mm";
            }

            if (!sheet.ByDay)
            {
                worksheet.Cell(row, 5).Value = hours[day];
                worksheet.Cell(row, 5).Style.NumberFormat.Format = "0.0";
            }

            worksheet.Cell(row, 6).Value = prices[day];
            worksheet.Cell(row, 2).Style.NumberFormat.Format = "yyyy/m/d";
            worksheet.Cell(row, 6).Style.NumberFormat.Format = "#,##0";
        }

        worksheet.Range(1, 1, 1, Columns).Merge();
        worksheet.Range(2, 2, 2, Columns).Merge();
        worksheet.Range(3, 2, 3, Columns).Merge();
        worksheet.Range(4, 2, 4, 3).Merge();
        worksheet.Range(4, 5, 4, 6).Merge();
        worksheet.Range(5, 2, 5, 3).Merge();
        worksheet.Range(5, 5, 5, 6).Merge();
        worksheet.Range(6, 2, 6, Columns).Merge();

        var table = worksheet.Range(1, 1, lastRow, Columns);
        table.Style.Border.OutsideBorder = XLBorderStyleValues.Thin;
        table.Style.Border.InsideBorder = XLBorderStyleValues.Thin;
        table.Style.Border.OutsideBorderColor = XLColor.Black;
        table.Style.Border.InsideBorderColor = XLColor.Black;
        table.Style.Alignment.Horizontal = XLAlignmentHorizontalValues.Center;
        table.Style.Alignment.Vertical = XLAlignmentVerticalValues.Center;

        // 模板里「项目名称」「主体名称」两个标签左对齐，数据区价格列加粗
        worksheet.Cell(2, 1).Style.Alignment.Horizontal = XLAlignmentHorizontalValues.Left;
        worksheet.Cell(3, 1).Style.Alignment.Horizontal = XLAlignmentHorizontalValues.Left;
        worksheet.Range(FirstDayRow, 6, lastRow, 6).Style.Font.Bold = true;

        double[] widths = [11, 12.2, 14, 16, 15.1, 18.1];
        for (var column = 1; column <= Columns; column++)
        {
            worksheet.Column(column).Width = widths[column - 1];
        }

        using var stream = new MemoryStream();
        workbook.SaveAs(stream);
        return stream.ToArray();
    }

    static string SheetName(string name)
    {
        var cleaned = new string(name.Where(c => c is not ('[' or ']' or ':' or '*' or '?' or '/' or '\\')).ToArray()).Trim();
        if (cleaned.Length == 0)
        {
            return "工时表";
        }

        return cleaned.Length <= 31 ? cleaned : cleaned[..31];
    }
}
