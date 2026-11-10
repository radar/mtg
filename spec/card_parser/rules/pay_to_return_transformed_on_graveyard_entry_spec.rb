# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Whenever ~ or another creature you control enters, if it entered from your graveyard or you cast it from your graveyard, you may pay {G}. If you do, exile ~, then return it to the battlefield transformed under its owner's control." do
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Larva {B}{G}
      Legendary Creature — Insect Warlock
      Whenever ~ or another creature you control enters, if it entered from your graveyard or you cast it from your graveyard, you may pay {G}. If you do, exile ~, then return it to the battlefield transformed under its owner's control.
      1/1
      ----
      Parsed Swarm
      Color Indicator: Black and green
      Legendary Creature — Insect Warlock
      3/3
    TEXT
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedLarva)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:larva) { ResolvePermanent("Parsed Larva", owner: p1) }

  def reanimate(owner: p1)
    bears = Card("Grizzly Bears", owner: owner)
    owner.graveyard.add(bears)
    Magic::Permanent.put_onto_battlefield(game:, card: bears, owner:, from_zone: owner.graveyard)
    game.settle!
  end

  def names = game.battlefield.controlled_by(p1).map(&:name)

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "transforms when you pay {G} for a creature that entered from your graveyard" do
    p1.add_mana(green: 1)
    reanimate
    game.resolve_choice!

    expect(names).to contain_exactly("Parsed Swarm", "Grizzly Bears")
    expect(p1.mana_pool.values.sum).to eq(0)
  end

  it "stays put when you decline" do
    p1.add_mana(green: 1)
    reanimate
    game.skip_choice!

    expect(names).to contain_exactly("Parsed Larva", "Grizzly Bears")
  end

  it "offers nothing without {G} to pay" do
    reanimate

    expect(game.choices).to be_empty
    expect(names).to include("Parsed Larva")
  end

  it "ignores a creature that enters from elsewhere" do
    p1.add_mana(green: 1)
    ResolvePermanent("Grizzly Bears", owner: p1)

    expect(game.choices).to be_empty
  end

  it "ignores an opponent's creature entering from their graveyard" do
    p1.add_mana(green: 1)
    reanimate(owner: p2)

    expect(game.choices).to be_empty
  end
end
