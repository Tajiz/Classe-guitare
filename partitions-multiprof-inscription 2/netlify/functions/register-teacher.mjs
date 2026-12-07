const SUPABASE_ORIGIN = "https://ahmnrwctachnqjazbwil.supabase.co";

function json(body,status=200){
  return new Response(JSON.stringify(body),{
    status,
    headers:{"content-type":"application/json; charset=utf-8","cache-control":"no-store"}
  });
}

export default async (request) => {
  if(request.method !== "POST") return json({message:"Méthode non autorisée."},405);

  const secret = Netlify.env.get("SUPABASE_SECRET_KEY");
  const expectedCode = Netlify.env.get("TEACHER_INVITE_CODE");
  if(!secret || !expectedCode) return json({message:"L’inscription professeur n’est pas encore configurée par l’administrateur."},503);

  let body;
  try{ body = await request.json(); }catch{ return json({message:"Demande invalide."},400); }

  const name=(body.name||"").trim();
  const email=(body.email||"").trim().toLowerCase();
  const password=body.password||"";
  const inviteCode=(body.inviteCode||"").trim().toUpperCase();

  if(!name || !email || !password || !inviteCode) return json({message:"Tous les champs sont obligatoires."},400);
  if(password.length < 8) return json({message:"Le mot de passe doit contenir au moins 8 caractères."},400);
  if(inviteCode !== expectedCode.trim().toUpperCase()) return json({message:"Code d’inscription professeur incorrect."},403);

  const response = await fetch(`${SUPABASE_ORIGIN}/auth/v1/admin/users`,{
    method:"POST",
    headers:{
      "apikey":secret,
      "Authorization":`Bearer ${secret}`,
      "Content-Type":"application/json"
    },
    body:JSON.stringify({
      email,
      password,
      email_confirm:true,
      user_metadata:{display_name:name,role:"teacher"}
    })
  });

  const data=await response.json().catch(()=>({}));
  if(!response.ok){
    const msg=(data.msg||data.message||data.error_description||"Impossible de créer ce compte.");
    return json({message:msg},response.status);
  }

  return json({ok:true,message:"Compte professeur créé."},201);
};
