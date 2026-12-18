import type {StaffRole} from "../types/database";
import {requireSupabase} from "./supabase";
export interface AppProfile {id:string;business_id:string;role:StaffRole;display_name:string;is_active:boolean;}
export async function createApplicationSession(accessToken:string){
 const response=await fetch("/api/auth/session",{method:"POST",headers:{"Content-Type":"application/json",Authorization:"Bearer "+accessToken},body:JSON.stringify({deviceLabel:deviceLabel()})});
 const result=await response.json().catch(()=>({error:"The server returned an unreadable session response."}));
 if(!response.ok)throw new Error(result.error||"Could not create a secure application session.");
 return result.session;
}
export async function signInWithPassword(email:string,password:string){
 const client=requireSupabase();
 const {data,error}=await client.auth.signInWithPassword({email:email.trim().toLowerCase(),password});
 if(error)throw error;
 const {data:profile,error:profileError}=await client.from("profiles").select("id,business_id,role,display_name,is_active").eq("id",data.user.id).maybeSingle();
 if(profileError){await client.auth.signOut();throw profileError;}
 if(!profile||!profile.is_active){await client.auth.signOut();throw new Error("This account is not active. Contact the business administrator.");}
 // Session creation is server-side because the RPC is restricted to service_role.
 try{await createApplicationSession(data.session.access_token);}catch(sessionError){await client.auth.signOut();throw sessionError;}
 return {user:data.user,profile:profile as AppProfile};
}
export async function signOut(){
 const client=requireSupabase();
 const {error}=await client.rpc("revoke_app_sessions");
 if(error)throw error;
 const {error:authError}=await client.auth.signOut();
 if(authError)throw authError;
}
function deviceLabel(){
 const ua=navigator.userAgent;
 return /Android/i.test(ua)?"Android device":/iPhone|iPad/i.test(ua)?"iOS device":/Windows/i.test(ua)?"Windows desktop":/Mac/i.test(ua)?"Mac desktop":"Browser device";
}
