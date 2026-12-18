import type {VercelRequest,VercelResponse} from "@vercel/node";
import {actor,run,send,body,inventoryFor} from "../../_lib/server";
export default async function handler(req:VercelRequest,res:VercelResponse){
 return run(res,async()=>{
  if(req.method!=="POST")return send(res,405,{error:"Method not allowed"});
  const {client,user}=await actor(req,["ADMIN_1","ADMIN_2"]);
  const p=body<{productId:number;inventory:"ADMIN_1"|"ADMIN_2";sealedQuantity:number;remainingVolumeMl:number;unitQuantity:number;reason:string}>(req);
  inventoryFor(user.role,p.inventory);
  if(!Number.isInteger(p.productId)||p.productId<=0)throw Object.assign(new Error("Valid product is required."),{status:400});
  const {data,error}=await client.rpc("galaxy_reconcile_inventory",{p_business_id:user.business_id,p_actor_id:user.id,p_actor_role:user.role,p_product_id:p.productId,p_sealed_quantity:p.sealedQuantity,p_remaining_volume_ml:p.remainingVolumeMl,p_unit_quantity:p.unitQuantity,p_reason:p.reason});
  if(error)throw error;return data;
 });
}