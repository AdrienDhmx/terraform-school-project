# TP

Réalisé par les étoiles flipantes (Juliann Merit et Adrien Dhommeaux)

## Phase 1 : Création d'une application web fonctionnelle de base

![Schema Phase 1](./resources/Phase1.svg)

### Choix techniques

L'infrastructure est déployée avec Terraform dans la région `us-east-1`.

- **Réseau :** un VPC `10.0.0.0/16` contient un sous-réseau public `10.0.1.0/24` dans la zone `us-east-1a`.
- **Accès à Internet :** une Internet Gateway et une table de routage (`0.0.0.0/0` vers la gateway) relient le sous-réseau à Internet. Les utilisateurs accèdent ainsi à l'application, et l'instance peut télécharger le code et les bibliothèques nécessaires.
- **Serveur :** une instance EC2 `t3.medium` sous Ubuntu 24.04, avec une IP publique, héberge l'application et la base de données.
- **Sécurité :** le Security Group autorise en entrée HTTP (port 80) pour l'application et SSH (port 22) pour l'administration, depuis `0.0.0.0/0`. Tout le trafic sortant est autorisé. Le port MySQL n'est pas ouvert : l'application accède à la base en local.

Au premier démarrage, un script user data installe Node.js et MySQL, télécharge le code de l'application, crée la base `STUDENTS` et sa table, puis lance l'application sur le port 80.

### Résultats obtenus

L'application est accessible depuis Internet en HTTP : la page d'accueil et la liste des étudiants (`/students`) répondent correctement.
L'ajout, la modification et la suppression d'étudiant fonctionne.

### Problème rencontré

Nous utilisions initialement une AMI Ubuntu 26.04, qui installe MySQL 8.4. Dans cette version, le plugin `mysql_native_password` est désactivé par défaut, ce qui faisait échouer le script à la création de l'utilisateur de la base. Nous sommes donc passés à Ubuntu 24.04, qui installe MySQL 8.0.


## Phase 2 : Découplage des composants de l'application

![Schema Phase 2](./resources/Phase2.svg)

### Choix techniques

La base de données est sortie de l'instance EC2 et confiée à un service managé, Amazon RDS. Le serveur web tourne sur une nouvelle instance dédiée.

- **Réseau :** deux sous-réseaux privés ont été ajoutés au VPC, `10.0.2.0/24` (`us-east-1a`) et `10.0.3.0/24` (`us-east-1b`). Leur table de routage n'a aucune route vers l'Internet Gateway. Ils forment le *DB subnet group* de RDS, qui exige deux zones de disponibilité même si la base n'est déployée que dans une seule.
- **Base de données :** une instance RDS MySQL 8.0 `db.t3.micro`, non accessible publiquement. Nous avons choisi la plus petite classe d'instance, suffisante pour le POC, afin de limiter les coûts.
- **Serveur web :** une nouvelle instance EC2 `t3.medium` (Ubuntu 24.04) dans le sous-réseau public. Son script user data (`UserdataScript-phase-2.sh`) installe uniquement Node.js et le client MySQL.
- **Sécurité :**
    - Le Security Group de la base n'autorise que le port 3306, et seulement depuis le Security Group du serveur web. La base est donc inaccessible depuis Internet et depuis les autres machines.
    - Les identifiants ne sont plus en dur. L'application lit au démarrage le secret `Mydbsecret` dans AWS Secrets Manager, grâce au rôle IAM `LabInstanceProfile`.
    - Le secret est géré par Terraform (`aws_secretsmanager_secret`). Son champ `host` reprend automatiquement l'adresse de la base RDS.
    - Dans le code Terraform, le mot de passe est une variable `sensitive` (`db_password`). Sa valeur est fournie dans `terraform.tfvars`, qui n'est pas versionné.
- **Migration :** les données ont été exportées de la base MySQL de l'instance de la phase 1 avec `mysqldump`, puis importées dans RDS depuis le serveur web.

### Résultats obtenus

- L'application répond en HTTP sur l'IP publique du serveur web (`terraform output webapp_public_ip`).
- Les données de la phase 1 sont bien présentes après la migration.
- L'ajout, la modification et la suppression d'étudiants fonctionnent et les données sont maintenant stockées dans RDS.
- La base de données et le serveur web sont indépendants donc le serveur web peut être remplacé sans perte de données.

### Problèmes rencontrés

- Le rôle de notre compte de lab n'a pas le droit d'utiliser AWS Cloud9. Le secret est donc créé par Terraform plutôt qu'avec le *Script-1*, et la migration (*Script-3*) a été lancée en SSH depuis les instances EC2.
- On n'avait pas supprimé la base RDS entre deux sessions de lab ce qui à consommer une bonne partie de 50$ offert.


## Phase 3 : Mise en œuvre de la haute disponibilité et de la capacité de mise à l'échelle élevée

![Schema Phase 3](./resources/Phase3.svg)

### Choix techniques

Le serveur web unique de la phase 2 est remplacé par un groupe d'instances identiques, réparties sur deux zones de disponibilité, derrière un load balancer.

- **Réseau :** un second sous-réseau public `10.0.4.0/24` est ajouté dans `us-east-1b`.
- **Équilibreur de charge :** un Application Load Balancer public écoute en HTTP sur le port 80 et répartit les requêtes vers un target group. Le health check sur `/` toutes les 15 s retire automatiquement une instance défaillante. Il est le seul point d'entrée de l'application.
- **Auto Scaling group :** au minimum 2 instances (une par zone, pour la haute disponibilité) et au maximum 4. Une politique de target tracking maintient le CPU moyen autour de 50 %. De cette façon, CloudWatch ajoute des instances quand la charge monte et en retire quand elle redescend. Son health check est celui de lu load balancer, donc une instance qui ne répond plus est remplacée.
- **Sécurité :**
    - SG du load balancer : port 80 depuis Internet.
    - SG des serveurs web : port 80 uniquement depuis le SG du load balancer. Les instances ne sont plus joignables directement en HTTP mais le port 22 est conservé pour l'accès en ssh.
    - SG de la bdd : port 3306 uniquement depuis le SG des serveurs web.
- Pour limiter les coûts on créé des instances `t3.micro` en considérant que le scaling horizontal compense leur faible puissance

### Résultats obtenus

L'application est accessible via l'URL du load balancer. L'ajout, la modification et la suppression d'étudiants fonctionnent et les servies des différentes instances renvoient toutes les mêmes données.
Au démarrage, le load balancer a lancé une instance dans `us-east-1a` et une dans `us-east-1b`.

**Test de charge** (Script-2, `loadtest --rps 1000 -c 500 -k`, limité à 7 minutes) :

| Mesure | Résultat |
| --- | --- |
| Requêtes envoyées | 419 881 (1 000 req/s pendant 420 s) |
| Erreurs | 7 (0,002 %) |
| Latence moyenne | 142 ms |
| Latence médiane / p95 / p99 | 122 ms / 232 ms / 351 ms |

Avec la mise à l'échelle, le CPU moyen du groupe est passé de 22 % à 61 %. L'alarme CloudWatch s'est déclenchée et le load balancer est passé de 2 à 3 instances**. Une fois le test terminé, l'alarme basse (`AlarmLow`) a ramené automatiquement le load balancer à 2 instances (scale in) environ 15 minutes plus tard.

### Problèmes rencontrés

- Terraform essayait de supprimer l'ancien SG des phases 1 et 2 avant de mettre à jour la règle du SG de la base qui le référençait encore. AWS refusait (`DependencyViolation`) et Terraform réessayait en boucle donc nous avons retiré la règle à la main, puis relancé avec `terraform apply`.


## Phase 4 : Packaging de l'application

![Schema Phase 4](./resources/Phase4.svg)

### Choix techniques

L'application est maintenant livrée sous forme d'image Docker stockée dans Amazon ECR. Les serveurs web de l'Auto Scaling group récupèrent l'image au démarrage et la lancent.

Pour le Dockerfile on a choisi `node:24-alpine` comme image de base car la version 24 de node est une LTS et les images alpines sont légères. L'image installe les dépendences avant la copie du code pour optimiser le cache avec la commande `npm ci --omit=dev`. Le module `aws-sdk` n'est pas dans le package.json et est ajouté avec `npm install --no-save --omit=dev aws-sdk@2`, comme dans les user data précédents. On utilise l'utilisateur node pour lancer le'application afin de limiter les privilèges.
Le registry est créé par terraform avec un scan de vulnétabilité à chaque push d'une image, et il ne garde que les 5 dernièes images pour ne pas consommer trop de stockage.
Pour tester l'application en local on a ajouté un compose.
Pour déployer sur un EC2 le script 4 installe docker et amazon-ecr-credential-helper, récupère l'image et lance le conteneur. 

Commandes utilisées pour construire et publier l'image :

```bash
REPO=$(terraform output -raw ecr_repository_url)
aws ecr get-login-password | docker login --username AWS --password-stdin ${REPO%%/*}
docker build --provenance=false -t $REPO:1.0.0 -t $REPO:latest app/
docker push $REPO:1.0.0 && docker push $REPO:latest
```

### Résultats obtenus

- Le scan ECR ne remonte aucune vulnérabilité sur l'image push sur le registry.
- L'application fonctionne en locale avec `docker compose up`.
- Sur AWS, les deux instances du load balancer ont été remplacées par des instances qui exécutent l'image `school-web:1.0.0`, l'application fonctionne normalement.

### Problèmes rencontrés

- Dans l'image, l'utilisateur `node` ne pouvait pas lire les fichiers (`permission denied` au démarrage). On a corrigé avec `COPY --chmod=a+rX`.
- Le compte lab bloque les rolling update des instances donc une nouvelle version ne s'applique qu'aux instances nouvellement lancées. Pour tester, on a dû terminer les anciennes instances et laisser le load balancer les remplacer par des instances utilisant la nouvelle version.


## Phase 5 : Mise en place d'une pipeline CI/CD

![Schema Phase 5](./resources/Phase5.svg)

### Choix techniques

Le code est hébergé sur GitHub, on a donc choisi GitHub Actions. La pipeline (`.github/workflows/ci-cd.yml`) est découpée en 5 jobs :

1. **Build :** `npm ci` puis construction de l'image Docker, sauvegardée en artefact pour les jobs suivants. L'image n'est construite qu'une seule fois, c'est la même image qui est testée puis déployée.
2. **Tests qualité :** `terraform fmt` et `terraform validate`, `npm audit`, puis un smoke test (`ci/smoke-test.sh`) qui lance l'image avec une base MySQL grâce au compose de la phase 4 et vérifie l'affichage, l'ajout, la modification et la suppression d'un étudiant.
3. **Packaging :** push de l'image sur ECR avec le SHA du commit comme tag.
4. **Test de charge :** `loadtest` (le même outil que le *Script-2*) sur l'image lancée dans le runner GitHub, à 200 req/s pendant 60 s. Le script `ci/load-test.mjs` fait échouer le job si plus de 1 % des requêtes échouent ou si le p95 dépasse 500 ms. Le test tourne dans le runner et pas sur AWS pour ne pas consommer de crédits du lab.
5. **Déploiement :** le tag `latest` est déplacé sur l'image validée, puis `terraform apply` met à jour le modèle de lancement. Un dernier contrôle vérifie que l'application répond via le load balancer.

Sur une pull request, seuls les jobs 1, 2 et 4 sont lancés car ils n'ont pas besoin d'accès à AWS. La pipeline complète est lancée sur un push sur `main`. Le job de déploiement utilise l'environnement GitHub `production`, ce qui permet d'exiger une validation manuelle avant de déployer.

Pour que la pipeline puisse lancer Terraform, l'état est maintenant stocké dans un bucket S3 (`backend.tf`). Le bucket est créé une seule fois à la main, puis l'état local est migré :

```bash
aws s3api create-bucket --bucket school-devops-tfstate-187556037909
aws s3api put-bucket-versioning --bucket school-devops-tfstate-187556037909 \
  --versioning-configuration Status=Enabled
terraform init -migrate-state
```

Terraform ne prend plus un tag d'image en variable : il résout le tag `latest` d'ECR en *digest* (`data "aws_ecr_image"`), et le modèle de lancement référence l'image par ce digest. Un `terraform apply` lancé depuis un poste déploie donc la même image que la pipeline, au lieu de revenir à une ancienne version, et les instances exécutent exactement l'image qui a été testée.

Les identifiants AWS sont stockés dans les secrets GitHub (`AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN`), avec le mot de passe de la base (`DB_PASSWORD`).

### Résultats obtenus

- Le smoke test et le test de charge passent en local sur l'image lancée avec le compose : 12 000 requêtes à 200 req/s, aucune erreur, p95 à 1 ms. Les deux scripts échouent bien quand l'application ne répond pas.
- Le workflow est validé par actionlint (qui lance aussi shellcheck sur les scripts).

// TODO: résultat déploiement avec CI/CD

### Problèmes rencontrés

- **Identifiants temporaires :** le lab AWS Academy ne fournit que des identifiants temporaires, qui expirent à chaque fin de session. Il faut donc remettre à jour les trois secrets AWS dans GitHub à chaque nouvelle session. Avec un vrai compte AWS, on utiliserait plutôt OIDC (un rôle IAM assumé par GitHub Actions, sans secret stocké).
- **Vulnérabilités des dépendances :** `npm audit` remonte 13 vulnérabilités (2 critiques, 8 hautes), notamment dans `mysql2` et `validator`. Elles viennent du code fourni, que l'on doit utiliser tel quel. L'audit ne bloque donc pas la pipeline mais le rapport est affiché dans le résumé du job.
- **Pas de rolling update :** comme en phase 4, le déploiement met à jour le modèle de lancement mais les instances déjà lancées gardent l'ancienne image. Seules les nouvelles instances (scale out ou remplacement d'une instance défaillante) exécutent la nouvelle version.
