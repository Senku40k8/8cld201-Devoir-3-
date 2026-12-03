# ---------- Étape 1 : compilation (image SDK, lourde) ----------
FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build
WORKDIR /src

# On copie d'abord le .csproj seul : tant qu'il ne change pas,
# Docker réutilise la couche "restore" en cache (build plus rapide).
COPY AspCoreNet/AspCoreNet.csproj AspCoreNet/
RUN dotnet restore AspCoreNet/AspCoreNet.csproj

# Puis le reste du code, et on publie en Release.
COPY AspCoreNet/ AspCoreNet/
RUN dotnet publish AspCoreNet/AspCoreNet.csproj -c Release -o /app/publish --no-restore /p:UseAppHost=false

# ---------- Étape 2 : exécution (image runtime, légère) ----------
FROM mcr.microsoft.com/dotnet/aspnet:10.0 AS final
WORKDIR /app

# Kestrel écoute en HTTP sur 8080 (App Service : WEBSITES_PORT=8080).
ENV ASPNETCORE_HTTP_PORTS=8080
EXPOSE 8080

COPY --from=build /app/publish .

# Utilisateur non-root fourni par l'image Microsoft.
USER $APP_UID

ENTRYPOINT ["dotnet", "AspCoreNet.dll"]
