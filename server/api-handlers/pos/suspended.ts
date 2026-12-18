import type {VercelRequest,VercelResponse} from "@vercel/node";
import {actor,run,send,body} from "../../_lib/server";
type SuspendedItem={productId:number;saleMode:"UNIT"|"SEALED_BOTTLE"|"SHOT";pourVariantId?:number|null;quantity:number;unitPrice:number};
export default async function handler(req:VercelRequest,res:VercelResponse){
 return run(res,async()=>{
  const {client,user}=await actor(req);
  if(req.method==="GET"){
   const {data,error}=await client.from("suspended_orders").select("*,suspended_order_items(*)").eq("business_id",user.business_id).eq("status","SUSPENDED").order("created_at",{ascending:false});
   if(error)throw error;return {orders:data};
  }
  if(req.method!=="POST")return send(res,405,{error:"Method not allowed"});
  const p=body<{action:"suspend"|"resume"|"delete";orderId?:string;orderLabel?:string;items?:SuspendedItem[];notes?:string}>(req);
  if(p.action==="suspend"){
   if(!p.items?.length)throw Object.assign(new Error("Cannot suspend an empty cart."),{status:400});
   const {data,error}=await client.rpc("galaxy_suspend_order",{p_business_id:user.business_id,p_actor_id:user.id,p_actor_role:user.role,p_order_label:p.orderLabel||"Held order",p_notes:p.notes||null,p_items:p.items});
   if(error)throw error;return data;
  }
  if(p.action==="load"){if(!p.orderId)throw Object.assign(new Error("Order ID required."),{status:400});const {data:order,error:orderError}=await client.from("suspended_orders").select("*").eq("id",p.orderId).eq("business_id",user.business_id).eq("status","SUSPENDED").maybeSingle();if(orderError)throw orderError;if(!order)throw Object.assign(new Error("Suspended order not found."),{status:404});const {data:items,error:itemError}=await client.from("suspended_order_items").select("*").eq("suspended_order_id",p.orderId).eq("business_id",user.business_id);if(itemError)throw itemError;return {order,items};}
  if(!p.orderId)throw Object.assign(new Error("Order ID required."),{status:400});
  const action=p.action==="resume"?"RESUME":p.action==="delete"?"CANCEL":null;
  if(!action)throw Object.assign(new Error("Unsupported suspended-order action."),{status:400});
  const {data,error}=await client.rpc("galaxy_update_suspended_order",{p_business_id:user.business_id,p_order_id:p.orderId,p_actor_id:user.id,p_action:action});
  if(error)throw error;return data;
 });
}