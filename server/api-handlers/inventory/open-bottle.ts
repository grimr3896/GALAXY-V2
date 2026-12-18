import type {VercelRequest,VercelResponse} from "@vercel/node";
import {actor,run,send,body,inventoryFor} from "../../_lib/server";
export default async function handler(req:VercelRequest,res:VercelResponse){
 return run(res,async()=>{
  if(req.method!=="POST")return send(res,405,{error:"Method not allowed"});
  const {client,user}=await actor(req,["ADMIN_1","ADMIN_2"]);
  const p=body<{productId:number;inventory:"ADMIN_1"|"ADMIN_2";quantity?:number}>(req);
  inventoryFor(user.role,p.inventory);
  const quantity=p.quantity||1;
  if(!Number.isInteger(p.productId)||p.productId<=0||!Number.isInteger(quantity)||quantity<=0)
   throw Object.assign(new Error("Product and positive bottle quantity are required."),{status:400});
  const {data,error}=await client.rpc("galaxy_open_bottles",{p_business_id:user.business_id,p_actor_id:user.id,p_actor_role:user.role,p_product_id:p.productId,p_quantity:quantity});
  if(error)throw error;return data;
 });
}