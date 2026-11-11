# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Mill three cards, then return an instant or sorcery card from your graveyard to your hand." do
  include_context "two player game"
  include CardParserHelpers

  let(:text) do
    "Parsed Inspiration {2}{U}\nSorcery\n" \
      "Mill three cards, then return an instant or sorcery card from your graveyard to your hand.\n"
  end
  let!(:card_class) { load_card(text) }

  before { go_to_main_phase! }

  def cast_it
    card = Card("Parsed Inspiration", owner: p1)
    p1.hand.add(card)
    p1.add_mana(blue: 3)
    p1.cast(card:) { _1.pay_mana(blue: 1, generic: { blue: 2 }) }
    game.stack.resolve!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "mills three, then returns an instant or sorcery from the graveyard, milled ones included" do
    shock = Card("Shock", owner: p1)
    p1.library.add(shock)
    cast_it

    # The spell itself was still on the stack, so it can't return itself.
    expect(game.choices.first.choices).to eq([shock])
    expect { game.resolve_choice!(target: nil) }.to raise_error(ArgumentError)

    game.resolve_choice!(target: shock)

    expect(p1.hand.cards).to include(shock)
    expect(p1.graveyard.cards.map(&:name)).to contain_exactly("Parsed Inspiration", "Forest", "Forest")
  end

  it "only mills when there is no instant or sorcery card to return" do
    cast_it

    expect(p1.graveyard.cards.map(&:name)).to contain_exactly("Parsed Inspiration", "Forest", "Forest", "Forest")
    expect(game.choices).to be_empty
  end
end
