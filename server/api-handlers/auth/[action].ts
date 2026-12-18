import type {VercelRequest,VercelResponse} from "@vercel/node";
import {db,send} from "../../_lib/server";
export default async function handler(req:VercelRequest,res:VercelResponse){
 if(req.method!=="POST")return send(res,405,{error:"Method not allowed"});
 try{
  const action=String(req.query.action||"");
  if(action==="session"){
   const token=(req.headers.authorization||"").replace(/^Bearer /,"");
   if(!token)return send(res,401,{error:"Sign in required"});
   const client=db();const {data:{user},error}=await client.auth.getUser(token);
   if(error||!user)return send(res,401,{error:"Invalid session"});
   const {data,error:profileError}=await client.from("profiles").select("id,is_active").eq("id",user.id).maybeSingle();
   if(profileError||!data?.is_active)return send(res,403,{error:"Account inactive"});
   const {data:session,error:sessionError}=await client.rpc("create_app_session",{p_user_id:user.id,p_device_label:String((req.body as {deviceLabel?:string})?.deviceLabel||"Browser device")});
   if(sessionError)throw sessionError;
   return send(res,200,{session});
  }
  return send(res,404,{error:"Unknown authentication action"});
 }catch(e){return send(res,500,{error:(e as Error).message});}
}
