require 'spec_helper'

RSpec.describe Magic::Cards::DaybreakCharger do
  include_context "two player game"


  context "ETB Event" do
    let!(:wood_elves) { ResolvePermanent("Wood Elves", owner: p1) }

    it "buffs a target" do
      cast_and_resolve(card: Card("Daybreak Charger"), player: p1)
      game.tick!
      expect(game.choices.last).to be_a(Magic::Choice::TriggerTarget)
      game.resolve_choice!(target: wood_elves)
      game.settle!
      expect(wood_elves.power).to eq(3)
    end
  end
end
