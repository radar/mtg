# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Return target Zombie creature card from your graveyard to the battlefield tapped." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Plot {3}{B}\nInstant\nChoose one —\n• Destroy target creature or planeswalker.\n" \
      "• Return target Zombie creature card from your graveyard to the battlefield tapped.\n"
  end

  let(:plot) { Card("Parsed Plot", owner: p1) }

  before { load_card(text) }

  def cast_mode(index, target)
    p1.hand.add(plot)
    p1.add_mana(black: 4)
    p1.cast(card: plot) do |action|
      action.choose_mode(plot.modes[index]) { _1.targeting(target) }
      action.pay_mana(generic: { black: 3 }, black: 1)
    end
    game.stack.resolve!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "returns the Zombie card tapped" do
    ghoul = Card("Walking Corpse", owner: p1)
    p1.graveyard.add(ghoul)
    cast_mode(1, ghoul)

    corpse = p1.creatures.find { _1.name == "Walking Corpse" }
    expect(corpse).to be_tapped
    expect(p1.graveyard.cards).not_to include(ghoul)
  end

  it "cannot target a non-Zombie creature card" do
    p1.graveyard.add(Card("Grizzly Bears", owner: p1))
    p1.graveyard.add(Card("Walking Corpse", owner: p1))
    p2.graveyard.add(Card("Walking Corpse", owner: p2))
    expect(plot.modes[1].new(game:, card: plot).target_choices.flatten.map(&:name)).to eq(["Walking Corpse"])
  end

  it "destroys a creature with the first mode" do
    bears = ResolvePermanent("Grizzly Bears", owner: p2)
    cast_mode(0, bears)
    expect(bears.zone).to be_nil
  end
end
