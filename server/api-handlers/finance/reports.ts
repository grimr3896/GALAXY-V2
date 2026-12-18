import type {VercelRequest,VercelResponse} from "@vercel/node";
import {actor,run,send} from "../../_lib/server";
export default async function handler(req:VercelRequest,res:VercelResponse){
 return run(res,async()=>{
  if(req.method!=="GET")return send(res,405,{error:"Method not allowed"});
  const {client,user}=await actor(req,["ADMIN_1","ADMIN_2"]);
  const from=String(req.query.from||new Date().toISOString().slice(0,10));
  const to=String(req.query.to||new Date().toISOString().slice(0,10));
  if(!/^\d{4}-\d{2}-\d{2}$/.test(from)||!/^\d{4}-\d{2}-\d{2}$/.test(to)||from>to)
   throw Object.assign(new Error("A valid report date range is required."),{status:400});
  let salesQuery=client.from("sales").select("id,total_amount,admin1_total,admin2_total,payment_method,status,created_at").eq("business_id",user.business_id).gte("created_at",from+"T00:00:00").lte("created_at",to+"T23:59:59").eq("status","COMPLETED");
  if(user.role==="ADMIN_2")salesQuery=salesQuery.gt("admin2_total",0);
  let expensesQuery=client.from("expenses").select("owner_code,amount,category,expense_date,status").eq("business_id",user.business_id).gte("expense_date",from).lte("expense_date",to).eq("status","ACTIVE");
  if(user.role==="ADMIN_2")expensesQuery=expensesQuery.eq("owner_code","ADMIN_2");
  const [{data:sales,error:se},{data:expenses,error:ee},{data:cashups,error:ce}]=await Promise.all([salesQuery,expensesQuery,client.from("cashups").select("*").eq("business_id",user.business_id).gte("shift_date",from).lte("shift_date",to)]);
  if(se)throw se;if(ee)throw ee;if(ce)throw ce;
  const sum=(xs:any[],key:string)=>xs.reduce((n,x)=>n+Number(x[key]||0),0);
  const scopedTotal=user.role==="ADMIN_2"?sum(sales||[],"admin2_total"):sum(sales||[],"total_amount");
  return {period:{from,to},sales:{count:sales?.length||0,total:scopedTotal,admin1:user.role==="ADMIN_2"?0:sum(sales||[],"admin1_total"),admin2:user.role==="ADMIN_2"?sum(sales||[],"admin2_total"):sum(sales||[],"admin2_total"),cash:sum((sales||[]).filter(x=>x.payment_method==="CASH"),user.role==="ADMIN_2"?"admin2_total":"total_amount"),mpesa:sum((sales||[]).filter(x=>x.payment_method==="MPESA"),user.role==="ADMIN_2"?"admin2_total":"total_amount")},expenses:{total:sum(expenses||[],"amount"),admin1:user.role==="ADMIN_2"?0:sum((expenses||[]).filter(x=>x.owner_code==="ADMIN_1"),"amount"),admin2:sum((expenses||[]).filter(x=>x.owner_code==="ADMIN_2"),"amount"),items:expenses},cashups};
 });
}