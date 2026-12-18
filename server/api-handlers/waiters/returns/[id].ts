import type {VercelRequest,VercelResponse} from "@vercel/node";
import {actor,run,send,body} from "../../../_lib/server";
export default async function handler(req:VercelRequest,res:VercelResponse){
 return run(res,async()=>{
  if(req.method!=="POST")return send(res,405,{error:"Method not allowed"});
  const {client,user}=await actor(req,["ADMIN_1","ADMIN_2"]);
  const id=String(req.query.id||"");
  const p=body<{decision:"ACCEPT"|"REJECT";notes?:string}>(req);
  if(!id)throw Object.assign(new Error("Return ID is required."),{status:400});
  const {data,error}=await client.rpc("galaxy_verify_waiter_return",{
   p_business_id:user.business_id,p_return_id:id,p_actor_id:user.id,
   p_actor_role:user.role,p_decision:p.decision,p_notes:p.notes||null
  });
  if(error)throw error;
  return data;
 });
}