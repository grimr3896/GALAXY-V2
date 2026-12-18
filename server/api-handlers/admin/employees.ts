import type {VercelRequest,VercelResponse} from "@vercel/node";
import {actor,run,send,body} from "../../_lib/server";
export default async function handler(req:VercelRequest,res:VercelResponse){
 return run(res,async()=>{
  const {client,user}=await actor(req,["ADMIN_1","ADMIN_2"]);
  if(req.method==="GET"){
   const {data,error}=await client.from("profiles").select("id,email,display_name,role,is_active,created_at").eq("business_id",user.business_id).order("created_at",{ascending:false});
   if(error)throw error;return {employees:data};
  }
  if(req.method==="POST"){
   const input=body<{email:string;display_name:string;role?:"CASHIER"}>(req);
   if(!input.email||!input.display_name)throw Object.assign(new Error("Email and display name are required."),{status:400});
   const {data,error}=await client.auth.admin.inviteUserByEmail(input.email,{data:{display_name:input.display_name}});
   if(error)throw error;
   const {error:upsertError}=await client.from("profiles").upsert({id:data.user.id,business_id:user.business_id,full_name:input.display_name,role_code:"CASHIER",is_active:false});
   if(upsertError)throw upsertError;
   return {invited:true,userId:data.user.id,message:"Invite sent. Activate the cashier after verifying their account."};
  }
  if(req.method==="PATCH"){
   if(user.role!=="ADMIN_1")throw Object.assign(new Error("Only ADMIN_1 can activate or deactivate staff accounts."),{status:403});
   const input=body<{userId:string;is_active:boolean}>(req);
   if(!input.userId||typeof input.is_active!=="boolean")throw Object.assign(new Error("User ID and account status are required."),{status:400});
   if(input.userId===user.id&&!input.is_active)throw Object.assign(new Error("You cannot deactivate your own administrator account."),{status:400});
   const {data,error}=await client.from("profiles").update({is_active:input.is_active,updated_at:new Date().toISOString()}).eq("id",input.userId).eq("business_id",user.business_id).eq("role_code","CASHIER").select("id,email,display_name,role,is_active").maybeSingle();
   if(error)throw error;if(!data)throw Object.assign(new Error("Cashier account not found."),{status:404});
   if(!input.is_active){const {error:sessionError}=await client.from("app_sessions").update({revoked_at:new Date().toISOString()}).eq("user_id",input.userId).is("revoked_at",null);if(sessionError)throw sessionError;}
   await client.from("audit_logs").insert({business_id:user.business_id,user_id:user.id,role_snapshot:user.role,action:input.is_active?"CASHIER_ACTIVATED":"CASHIER_DEACTIVATED",entity_type:"profile",record_id:input.userId,new_value:{is_active:input.is_active}});
   return {employee:data};
  }
  return send(res,405,{error:"Method not allowed"});
 });
}