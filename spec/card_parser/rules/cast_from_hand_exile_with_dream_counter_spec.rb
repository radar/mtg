# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Whenever you cast an instant or sorcery spell from your hand, exile that card with a dream counter on it instead of putting it into your graveyard as it resolves." do
  include_context "two player game"

  let(:text) do
    "Parsed Dream Giant {2}{R}{R}\nCreature — Giant Wizard\n" \
      "Whenever you cast an instant or sorcery spell from your hand, exile that card with a dream counter on it instead of putting it into your graveyard as it resolves.\n4/4\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedDreamGiant)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  before { go_to_main_phase! }

  let!(:giant) { ResolvePermanent("Parsed Dream Giant", owner: p1) }

  def cast_bolt(player, target)
    bolt = Card("Lightning Bolt", owner: player)
    player.hand.add(bolt)
    player.add_mana(red: 1)
    player.cast(card: bolt) { |a| a.pay_mana(red: 1).targeting(target) }
    game.stack.resolve!
    game.settle!
    bolt
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "exiles the spell with a dream counter instead of putting it in the graveyard" do
    bolt = cast_bolt(p1, p2)

    expect(p2.life).to eq(17)
    expect(bolt.zone).to be_exile
    expect(bolt.dream_counter).to be(true)
    expect(p1.graveyard.cards).not_to include(bolt)
  end

  it "ignores the opponent's spells" do
    go_to_main_phase_for!(p2)
    bolt = cast_bolt(p2, p1)

    expect(bolt.zone).to be_graveyard
  end

  it "ignores creature spells" do
    bears = Card("Grizzly Bears", owner: p1)
    p1.hand.add(bears)
    p1.add_mana(green: 2)
    p1.cast(card: bears) { |a| a.pay_mana(generic: { green: 1 }, green: 1) }
    game.stack.resolve!
    game.settle!

    expect(bears.dream_counter).to be_falsy
  end
end
