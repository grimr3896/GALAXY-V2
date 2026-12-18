import type {VercelRequest,VercelResponse} from "@vercel/node";
import {actor,run,send,body,inventoryFor} from "../../_lib/server";
export default async function handler(req:VercelRequest,res:VercelResponse){
 return run(res,async()=>{
  const {client,user}=await actor(req,["ADMIN_1","ADMIN_2"]);
  if(req.method!=="POST")return send(res,405,{error:"Method not allowed"});
  const p=body<{productId:number;inventory:"ADMIN_1"|"ADMIN_2";quantity:number;unitPurchaseCost:number;supplierName?:string;referenceNote?:string}>(req);
  inventoryFor(user.role,p.inventory);
  if(!Number.isInteger(p.productId)||p.productId<=0||!Number.isInteger(p.quantity)||p.quantity<=0||!Number.isFinite(p.unitPurchaseCost)||p.unitPurchaseCost<0)
   throw Object.assign(new Error("Valid product, positive quantity and non-negative unit cost are required."),{status:400});
  const {data,error}=await client.rpc("galaxy_receive_stock",{
   p_business_id:user.business_id,p_actor_id:user.id,p_actor_role:user.role,
   p_product_id:p.productId,p_quantity:p.quantity,p_unit_purchase_cost:p.unitPurchaseCost,
   p_supplier_name:p.supplierName||null,p_reference_note:p.referenceNote||null
  });
  if(error)throw error;
  return data;
 });
}