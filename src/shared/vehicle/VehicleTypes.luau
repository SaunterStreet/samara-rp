--!strict

export type Wheel = {
	name: string,
	mount: Vector3,
	front: boolean,
	driven: boolean,
	visual: Part,
	joint: Motor6D,
	attachment: Attachment,
	force: VectorForce,
	length: number,
	spin: number,
	steering: number,
	grounded: boolean,
}
export type Vehicle = {
	model: Model,
	chassis: Part,
	seat: VehicleSeat,
	prompt: ProximityPrompt,
	wheels: { Wheel },
}

return {}
