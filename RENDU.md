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
