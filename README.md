# 8CLD201 — Devoir 3 — Base

Dépôt de départ du devoir 3. Clonez-le dans un dépôt Azure DevOps qui vous appartient. Ne poussez pas votre travail ici.

Le site ASP.NET Core (.NET 10) est déjà écrit. Il lit deux secrets dans Key Vault, affiche les miniatures du conteneur privé `images`, répond sur `/health` et attend 800 ms sur `/lent`. Le dossier `images` contient `foret.png`, `lac.png` et `nord.png`. Le script `scripts/generer-charge.ps1` appelle `/lent`.

Le dépôt ne contient ni Dockerfile, ni Bicep, ni pipeline. Ces fichiers sont le travail à remettre. Le contrat complet est dans `Devoir 3 - Description du projet.docx`, aussi publié sur Moodle.

## Description du projet Azure DevOps

> Dépôt de départ du devoir 3 (automne 2026). Le site ASP.NET Core est déjà écrit : il relit deux secrets dans Key Vault, affiche les miniatures d'un conteneur privé, répond sur /health et attend 800 ms sur /lent. Les étudiants clonent ce dépôt et ajoutent le Dockerfile, le Bicep et le pipeline. Le travail ne se pousse pas ici.
