using Microsoft.Extensions.DependencyInjection;

namespace KMH.RecordSheets;

/// <summary>Shell 用 DataTemplate 建页面时不一定走容器，这里统一取实例。</summary>
public static class ServiceHelper
{
    static IServiceProvider? _services;

    public static void Initialize(IServiceProvider services) => _services = services;

    public static T GetRequiredService<T>() where T : notnull
        => (_services ?? throw new InvalidOperationException("ServiceHelper 未初始化。"))
            .GetRequiredService<T>();
}
