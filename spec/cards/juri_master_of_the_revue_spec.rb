require 'spec_helper'

RSpec.describe Magic::Cards::JuriMasterOfTheRevue do
  include_context "two player game"

  it "ignores a sacrifice made by an opponent" do
    source = juri
    land = ResolvePermanent("Forest", owner: p2)
    expect do
      land.sacrifice!
      game.settle!
    end.not_to change { [source.power, p1.hand.count] }
  end

  let!(:juri) { ResolvePermanent("Juri, Master Of The Revue", owner: p1) }

  it "gets a +1/+1 counter when you sacrifice a permanent" do
    ResolvePermanent("Forest", owner: p1).sacrifice!
    game.settle!

    expect(juri.power).to eq(2)
  end

  it "uses its last battlefield power even after its card returns" do
    juri.add_counter("+1/+1", amount: 3)
    game.tick!
    juri.destroy!
    game.settle!
    juri.card.return_to_battlefield!
    game.resolve_choice!(target: p2)
    expect(p2.life).to eq(16)
  end

  it "deals damage equal to its power to any target when it dies" do
    juri.destroy!
    game.settle!

    game.resolve_choice!(target: p2)

    expect(p2.life).to eq(19)
  end
end
