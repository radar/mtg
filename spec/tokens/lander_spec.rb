# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::Tokens::Lander do
  include_context "two player game"

  # The opening hand takes seven of these.
  def p1_library = Array.new(8) { Card("Forest") } + [Card("Grizzly Bears"), Card("Island")]

  let!(:lander) do
    ResolvePermanent("Grizzly Bears", owner: p1).create_token(token: described_class)
    game.settle!
    p1.permanents.by_name("Lander").first
  end

  it "is an artifact Lander token" do
    expect(lander).to be_token
    expect(lander.type?("Artifact")).to eq(true)
    expect(lander.type?("Lander")).to eq(true)
  end

  it "{2}, {T}, sacrifice it: search for a basic land, put it onto the battlefield tapped" do
    p1.add_mana(green: 2)
    p1.activate_ability(ability: lander.activated_abilities.first) { _1.pay_mana(generic: { green: 2 }) }
    game.stack.resolve!

    choice = game.choices.last
    expect(choice.choices).to all(be_basic_land)
    island = choice.choices.find { _1.name == "Island" }
    game.resolve_choice!(targets: [island])

    land = p1.permanents.by_name("Island").first
    expect(land).to be_tapped
    expect(p1.library).not_to include(island)
    expect(p1.permanents.by_name("Lander")).to be_empty
  end
end
