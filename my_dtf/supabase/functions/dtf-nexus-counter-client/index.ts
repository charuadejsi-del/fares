// Independent MY DTF NEXUS only. Account creation is admin-only.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";
const cors={"Access-Control-Allow-Origin":"*","Access-Control-Allow-Headers":"authorization, x-client-info, apikey, content-type","Access-Control-Allow-Methods":"POST, OPTIONS","Cache-Control":"no-store"};
const json=(body:unknown,status=200)=>new Response(JSON.stringify(body),{status,headers:{...cors,"Content-Type":"application/json"}});
const opts={auth:{persistSession:false,autoRefreshToken:false}};
Deno.serve(async(req)=>{
 if(req.method==="OPTIONS")return new Response(null,{status:204,headers:cors});
 if(req.method!=="POST")return json({error:"Méthode non autorisée"},405);
 try {
 const url=Deno.env.get("SUPABASE_URL")??"";
 if(new URL(url).hostname!=="pxifieuohgthtqkwasug.supabase.co")return json({error:"Configuration invalide"},503);
 const token=req.headers.get("Authorization")?.match(/^Bearer (.+)$/i)?.[1];
 if(!token)return json({error:"Authentification requise"},401);
 const auth=createClient(url,Deno.env.get("SUPABASE_ANON_KEY")!,opts);
 const {data:{user},error:authError}=await auth.auth.getUser(token);
 if(authError||!user)return json({error:"Authentification requise"},401);
 const admin=createClient(url,Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,opts);
 const {data:actor,error:roleError}=await admin.from("dtf_profiles").select("role,active").eq("id",user.id).maybeSingle();
 if(roleError||actor?.role!=="admin"||actor.active!==true)return json({error:"Réservé à l’administrateur"},403);
 let b:Record<string,unknown>;
 try{b=await req.json()}catch{return json({error:"Requête invalide"},400)}
 if(!b||typeof b!=="object")return json({error:"Requête invalide"},400);
 const str=(v:unknown)=>typeof v==="string"?v.trim():"";
 const promoteId=str(b.promote_id);
 const promoting=promoteId!=="";
 if(promoting&&!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(promoteId))return json({error:"Requête invalide"},400);
 let name=str(b.full_name),phoneRaw=str(b.phone);const email=str(b.email).toLowerCase(),password=typeof b.password==="string"?b.password:"";
 if(promoting){
 const {data:guest,error:guestError}=await admin.from("dtf_profiles").select("full_name,phone,is_guest,active,role").eq("id",promoteId).maybeSingle();
 if(guestError)return json({error:"Service temporairement indisponible"},503);
 if(!guest||guest.is_guest!==true||guest.active!==true||guest.role!=="client")return json({error:"Client de passage introuvable"},404);
 name=guest.full_name;phoneRaw=guest.phone;
 }
 let phone=phoneRaw.replace(/[\s().-]/g,"");
 if(/^\+213[567]\d{8}$/.test(phone))phone="0"+phone.slice(4);
 if(/^00213[567]\d{8}$/.test(phone))phone="0"+phone.slice(5);
 if(/^213[567]\d{8}$/.test(phone))phone="0"+phone.slice(3);
 if(name.length<2||name.length>120||!/^0[567]\d{8}$/.test(phone)||email.length>254||!(/^[^\s@]+@[^\s@]+\.[^\s@]+$/).test(email)||password.length<12||password.length>72||b.email_verified!==true)return json({error:"Vérifiez les informations, le téléphone algérien et le consentement du client."},400);
 const local=phone.slice(1);
 let dupQuery=admin.from("dtf_profiles").select("id").in("phone",[phone,phoneRaw,"+213"+local,"00213"+local,"213"+local]);
 if(promoting)dupQuery=dupQuery.neq("id",promoteId);
 const {data:duplicates,error:lookupError}=await dupQuery.limit(1);
 if(lookupError)return json({error:"Vérification du téléphone impossible"},503);
 if(duplicates?.length)return json({error:"Téléphone déjà enregistré. Recherchez le client existant."},409);
 const {data:created,error:createError}=await admin.auth.admin.createUser(promoting?{id:promoteId,email,password,email_confirm:true}:{email,password,email_confirm:true});
 const id=created?.user?.id;
 if(createError||!id)return json({error:"Création impossible. Vérifiez que le courriel n’est pas déjà utilisé et que le mot de passe respecte les exigences."},409);
 if(promoting){
 const {error:promoteError}=await admin.rpc("dtf_nexus_guest_promote",{p_id:id});
 if(promoteError){
 const {error:cleanupError}=await admin.auth.admin.deleteUser(id);
 return json({error:cleanupError?"Compte non finalisé. Contactez le support avant de réessayer.":"Conversion impossible. Vous pouvez réessayer."},500);
 }
 return json({id});
 }
 const {error:profileError}=await admin.from("dtf_profiles").insert({id,role:"client",full_name:name,phone});
 if(profileError){
 const {error:cleanupError}=await admin.auth.admin.deleteUser(id);
 return json({error:cleanupError?"Compte non finalisé. Contactez le support avant de réessayer.":"Profil non créé. Vous pouvez réessayer."},500);
 }
 return json({id});
 }catch{return json({error:"Service temporairement indisponible"},500)}
});
