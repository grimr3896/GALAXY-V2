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
  const p=body<{action:"suspend"|"resume"|"delete";orderId?:string;orderLabel?:string;items?:SuspendedItem[];notes?:string;discountType?:"NONE"|"PERCENT"|"AMOUNT";discountValue?:number}>(req);
  if(p.action==="suspend"){
   if(!p.items?.length)throw Object.assign(new Error("Cannot suspend an empty cart."),{status:400});
   if(p.items.some(x=>!Number.isInteger(x.productId)||x.productId<=0||!Number.isInteger(x.quantity)||x.quantity<=0||!Number.isFinite(x.unitPrice)||x.unitPrice<0))throw Object.assign(new Error("Suspended order contains an invalid item."),{status:400});
   const {data:order,error}=await client.from("suspended_orders").insert({
    business_id:user.business_id,order_label:(p.orderLabel||"Held order").slice(0,120),
    cashier_id:user.id,discount_type:p.discountType||"NONE",discount_value:p.discountValue||0,
    notes:p.notes||null,status:"SUSPENDED"
   }).select().single();
   if(error)throw error;
   const rows=p.items.map(x=>({business_id:user.business_id,suspended_order_id:order.id,product_id:x.productId,sale_mode:x.saleMode,pour_variant_id:x.pourVariantId||null,quantity:x.quantity,unit_price:x.unitPrice}));
   const {error:itemError}=await client.from("suspended_order_items").insert(rows);
   if(itemError){await client.from("suspended_orders").delete().eq("id",order.id).eq("business_id",user.business_id);throw itemError;}
   return {order,items:rows};
  }
  if(!p.orderId)throw Object.assign(new Error("Order ID required."),{status:400});
  const status=p.action==="resume"?"RESUMED":p.action==="delete"?"CANCELLED":null;
  if(!status)throw Object.assign(new Error("Unsupported suspended-order action."),{status:400});
  const {data,error}=await client.from("suspended_orders").update({status,updated_at:new Date().toISOString()}).eq("id",p.orderId).eq("business_id",user.business_id).eq("status","SUSPENDED").select().maybeSingle();
  if(error)throw error;if(!data)throw Object.assign(new Error("Suspended order not found."),{status:404});
  if(p.action==="resume"){const {data:items,error:itemError}=await client.from("suspended_order_items").select("*").eq("suspended_order_id",p.orderId).eq("business_id",user.business_id);if(itemError)throw itemError;return {order:data,items};}
  return {order:data};
 });
}