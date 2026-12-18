import {createClient, type SupabaseClient} from "@supabase/supabase-js";
import type {VercelRequest,VercelResponse} from "@vercel/node";

export type Role="ADMIN_1"|"ADMIN_2"|"CASHIER";
export interface Actor {id:string;business_id:string;role:Role;display_name:string|null;is_active:boolean;}
export function db():SupabaseClient{
 const url=process.env.SUPABASE_URL||process.env.VITE_SUPABASE_URL;
 const key=process.env.SUPABASE_SECRET_KEY;
 if(!url||!key)throw new Error("Server Supabase environment is incomplete.");
 return createClient(url,key,{auth:{persistSession:false,autoRefreshToken:false}});
}
export function send(res:VercelResponse,status:number,payload:unknown){return res.status(status).json(payload);}
export function method(req:VercelRequest,allowed:string[]){if(!allowed.includes(req.method||""))throw Object.assign(new Error("Method not allowed"),{status:405});}
export async function actor(req:VercelRequest,roles?:Role[]):Promise<{client:SupabaseClient;user:Actor}>{
 const auth=req.headers.authorization||"";
 if(!auth.startsWith("Bearer "))throw Object.assign(new Error("Sign in required."),{status:401});
 const client=db();
 const {data:{user},error}=await client.auth.getUser(auth.slice(7));
 if(error||!user)throw Object.assign(new Error("Invalid or expired session."),{status:401});
 const {data:profile,error:profileError}=await client.from("profiles").select("id,business_id,role,display_name,is_active").eq("id",user.id).maybeSingle();
 if(profileError||!profile||!profile.is_active)throw Object.assign(new Error("Account is inactive or not provisioned."),{status:403});
 const p=profile as Actor;
 const {data:activeSession,error:sessionError}=await client.from("app_sessions").select("id").eq("user_id",user.id).is("revoked_at",null).gt("expires_at",new Date().toISOString()).order("created_at",{ascending:false}).limit(1).maybeSingle();
 if(sessionError||!activeSession)throw Object.assign(new Error("Your application session has expired. Sign in again."),{status:401});
 if(roles&&!roles.includes(p.role))throw Object.assign(new Error("You do not have permission to perform this action."),{status:403});
 return {client,user:p};
}
export async function run(res:VercelResponse,fn:()=>Promise<unknown>){try{return send(res,200,await fn());}catch(e){const err=e as Error&{status?:number;code?:string};return send(res,err.status||500,{error:err.message||"Unexpected server error",code:err.code});}}
export function body<T>(req:VercelRequest):T{if(!req.body||typeof req.body!=="object")throw Object.assign(new Error("A JSON request body is required."),{status:400});return req.body as T;}
export function inventoryFor(role:Role,requested:string){if(role==="CASHIER")throw Object.assign(new Error("Cashiers cannot access inventory management."),{status:403});if(role!==requested)throw Object.assign(new Error("You may only manage your assigned inventory."),{status:403});}
