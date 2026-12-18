import type {VercelRequest,VercelResponse} from "@vercel/node";
import {actor,run,send,body,inventoryFor} from "../../_lib/server";
export default async function handler(req:VercelRequest,res:VercelResponse){
 return run(res,async()=>{
  const {client,user}=await actor(req,["ADMIN_1","ADMIN_2"]);
  if(req.method==="GET"){
   const inv=String(req.query.inventory||user.role);inventoryFor(user.role,inv);
   const [{data,error},{data:stock,error:stockError}]=await Promise.all([client.from("products").select("*,product_pour_variants(*)").eq("business_id",user.business_id).eq("inventory_code",inv).order("name"),client.from("inventories").select("product_id,sealed_quantity,opened_bottles_count,remaining_volume_ml,unit_quantity").eq("business_id",user.business_id).eq("owner_code",inv)]);
   if(error)throw error;if(stockError)throw stockError;const byProduct=new Map((stock||[]).map(row=>[row.product_id,row]));return {products:(data||[]).map(p=>({...p,inventory:byProduct.get(p.id)||null}))};
  }
  if(req.method==="POST"){
   const p=body<Record<string,unknown>>(req);const inv=String(p.inventory_code||user.role);inventoryFor(user.role,inv);
   const allowed=["name","category_id","selling_price","shot_selling_price","shot_size_ml","bottle_size_ml","unit_type","is_liquor","allow_shot_sales","purchase_price","buying_price_per_ml","low_stock_threshold","image_url","sku","barcode","description","inventory_code","is_active","unit_volume_ml","cost_price","selling_price_compat"];
   const clean=Object.fromEntries(Object.entries(p).filter(([k])=>allowed.includes(k)));
   if(typeof clean.name!=="string"||!clean.name.trim())throw Object.assign(new Error("Product name is required."),{status:400});
   const {data,error}=await client.from("products").insert({...clean,business_id:user.business_id,inventory_code:inv,created_by:user.id}).select().single();
   if(error)throw error;
   const {error:inventoryError}=await client.from("inventories").insert({business_id:user.business_id,product_id:data.id,owner_code:inv,sealed_quantity:0,opened_bottles_count:0,remaining_volume_ml:0,unit_quantity:0});
   if(inventoryError){await client.from("products").delete().eq("id",data.id).eq("business_id",user.business_id);throw inventoryError;}
   return {product:data,inventoryCreated:true};
  }
  return send(res,405,{error:"Method not allowed"});
 });
}