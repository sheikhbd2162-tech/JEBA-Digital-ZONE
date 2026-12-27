export type Service = {id:string;name:string;description:string|null;price:number;is_active:boolean;category_id:string|null};
export type Category = {id:string;name:string;sort_order:number};
export type Profile = {id:string;full_name:string|null;phone:string|null;role:string};
