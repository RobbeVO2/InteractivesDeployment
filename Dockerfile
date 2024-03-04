FROM mcr.microsoft.com/dotnet/aspnet:7.0 AS runtime
ADD ./ /app
ENV ASPNETCORE_URLS=http://*:{PORT}
WORKDIR /app
ENTRYPOINT [ "dotnet", "UI_MVC/bin/Debug/net7.0/UI_MVC.dll" ]
