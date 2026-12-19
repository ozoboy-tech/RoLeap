import { handle } from "./handler.mts";

// Déploiement et planification manuels. Aucune clé dans le client Flutter.
Deno.serve((request: Request) => handle(request, (name) => Deno.env.get(name)));
